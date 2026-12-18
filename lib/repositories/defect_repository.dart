import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/failure.dart';
import '../core/result/result.dart';
import '../models/defect.dart';
import '../models/new_defect.dart';

/// Gives the same DefectRepository to everyone who asks for it.
/// Rebuilt when the user changes, so nothing of the previous user remains.
final defectRepositoryProvider = Provider<DefectRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return DefectRepository(Supabase.instance.client);
});

/// Reads and reports defects (#25).
class DefectRepository {
  const DefectRepository(this._client);

  final SupabaseClient _client;
  static const _pageSize = 1000;

  /// Largest photo the photos bucket accepts.
  static const maxPhotoBytes = 5 * 1024 * 1024;

  /// Errors after which report_defect saved nothing for sure, so the
  /// uploaded photo can be removed.
  static const _rejected = {
    '42501',
    '22023',
    '23503',
    '23505',
    '23514',
    '22P02',
  };

  /// Defects the user can access, newest first. With [projectId] only the
  /// defects of that project, with [taskId] only those of that task.
  /// Photos are signed with one request (1 h).
  Future<Result<List<DefectSummary>>> fetchAll({
    String? projectId,
    String? taskId,
  }) {
    return guard(() async {
      final rows = <Map<String, dynamic>>[];
      while (true) {
        var query = _client.from('defect_overview').select();
        if (projectId != null) query = query.eq('project_id', projectId);
        if (taskId != null) query = query.eq('task_id', taskId);
        final page = await query
            .order('created_at', ascending: false)
            .order('defect_id', ascending: true)
            .range(rows.length, rows.length + _pageSize - 1);
        rows.addAll(page);
        if (page.length < _pageSize) break;
      }
      final urls = await _signedUrls(
        {
          for (final row in rows)
            if (row['photo_path'] case final String path) path,
        }.toList(),
      );
      return [
        for (final row in rows)
          DefectSummary.fromJson(row, imageUrl: urls[row['photo_path']]),
      ];
    });
  }

  /// Ids of the apartments a task covers (task_by_apartment): its own
  /// apartments, every apartment of its floor or of the whole building.
  Future<Result<Set<String>>> fetchTaskApartmentIds(String taskId) {
    return guard(() async {
      final ids = <String>{};
      var offset = 0;
      while (true) {
        final rows = await _client
            .from('task_by_apartment')
            .select('apartment_id')
            .eq('task_id', taskId)
            .order('apartment_id', ascending: true)
            .range(offset, offset + _pageSize - 1);
        ids.addAll(rows.map((row) => row['apartment_id'] as String));
        offset += rows.length;
        if (rows.length < _pageSize) return ids;
      }
    });
  }

  /// Uploads the [photo] (if any), then saves the defect, its history and the
  /// photo row in one transaction (report_defect). Returns the defect id.
  ///
  /// The photo path is the same on every retry, so a retry replaces the file
  /// instead of adding a new one. When the database rejects the defect, the
  /// uploaded file is removed again.
  Future<Result<String>> report(NewDefect defect, {Uint8List? photo}) {
    return guard(() async {
      final bucket = _client.storage.from('photos');
      if (photo != null) {
        if (photo.isEmpty || photo.length > maxPhotoBytes) {
          throw ArgumentError('Expected a non-empty JPEG up to 5 MiB');
        }
        await bucket.uploadBinary(
          defect.photoPath,
          photo,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
      }
      try {
        return await _client.rpc<String>(
          'report_defect',
          params: {
            'p_defect_id': defect.id,
            'p_task_id': defect.taskId,
            'p_note': defect.note,
            'p_severity': defect.severity.value,
            'p_apartment_id': defect.apartmentId,
            'p_due_date': defect.dueDate?.toIso8601String().split('T').first,
            'p_photo_id': photo == null ? null : defect.photoId,
          },
        );
      } on PostgrestException catch (error) {
        // A lost response may hide a saved defect: then the file stays and
        // the retry with the same ids finds the defect.
        if (photo != null && _rejected.contains(error.code)) {
          try {
            await bucket.remove([defect.photoPath]);
          } catch (cleanupError) {
            debugPrint(
              'Photo cleanup failed for ${defect.photoPath}: $cleanupError',
            );
          }
        }
        rethrow;
      }
    });
  }

  /// One defect with all its photos and its history (screen 13).
  Future<Result<DefectDetail>> fetchDetail(String defectId) {
    return guard(() async {
      final (row, photos, events) = await (
        _client
            .from('defect_overview')
            .select()
            .eq('defect_id', defectId)
            .single(),
        _client
            .from('photo')
            .select('storage_path')
            .eq('defect_id', defectId)
            .order('created_at', ascending: true)
            .order('id', ascending: true),
        _client
            .from('defect_event')
            .select(
              'id, new_status, entry, created_at, author:profile(full_name)',
            )
            .eq('defect_id', defectId)
            .order('created_at', ascending: true)
            .order('id', ascending: true),
      ).wait;
      final paths = [for (final p in photos) p['storage_path'] as String];
      final urls = await _signedUrls(paths);
      return DefectDetail(
        summary: DefectSummary.fromJson(row, imageUrl: urls[row['photo_path']]),
        photoUrls: [for (final path in paths) ?urls[path]],
        events: events.map(DefectEvent.fromJson).toList(),
      );
    });
  }

  /// Moves the defect from [from] to [to] and writes it to the history.
  /// [Failure.conflict] when someone else changed the status in the meantime.
  Future<Result<void>> changeStatus(
    String defectId, {
    required DefectStatus from,
    required DefectStatus to,
    String? note,
  }) {
    return guard(() async {
      try {
        await _client.rpc<void>(
          'change_defect_status',
          params: {
            'p_defect_id': defectId,
            'p_from': from.value,
            'p_to': to.value,
            'p_note': note,
          },
        );
        return true;
      } on PostgrestException catch (error) {
        // 40001: the status is no longer the one the user saw.
        if (error.code == '40001') return false;
        rethrow;
      }
    }).then(
      (result) => switch (result) {
        Success(value: true) => const Success(null),
        Success() => const Failed(Failure.conflict),
        Failed(:final failure) => Failed(failure),
      },
    );
  }

  /// Adds a note and/or a photo to the history. [entryId] is created once
  /// per entry; a retry with the same id saves nothing twice. The photo is
  /// uploaded first to {project_id}/defects/{entryId}.jpg.
  Future<Result<void>> addEntry(
    String projectId,
    String defectId, {
    String? note,
    Uint8List? photo,
    required String entryId,
  }) {
    return guard(() async {
      final path = '$projectId/defects/$entryId.jpg';
      final bucket = _client.storage.from('photos');
      if (photo != null) {
        if (photo.isEmpty || photo.length > maxPhotoBytes) {
          throw ArgumentError('Expected a non-empty JPEG up to 5 MiB');
        }
        await bucket.uploadBinary(
          path,
          photo,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
      }
      try {
        await _client.rpc<void>(
          'add_defect_entry',
          params: {
            'p_defect_id': defectId,
            'p_entry_id': entryId,
            'p_note': note,
            'p_with_photo': photo != null,
          },
        );
      } on PostgrestException catch (error) {
        if (photo != null && _rejected.contains(error.code)) {
          try {
            await bucket.remove([path]);
          } catch (cleanupError) {
            debugPrint('Photo cleanup failed for $path: $cleanupError');
          }
        }
        rethrow;
      }
    });
  }

  /// Links for the photos with one request. A missing file gets no link.
  Future<Map<String, String>> _signedUrls(List<String> paths) async {
    if (paths.isEmpty) return {};
    final results = await _client.storage
        .from('photos')
        .createSignedUrlsResult(paths, 3600);
    return {
      for (final result in results)
        if (result is SignedUrlSuccess) result.path: result.signedUrl,
    };
  }
}
