import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/photo.dart';

final photoRepositoryProvider = Provider<PhotoRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return PhotoRepository(Supabase.instance.client);
});

class PhotoRepository {
  const PhotoRepository(this._client);

  final SupabaseClient _client;
  static const _pageSize = 1000;

  Future<Result<List<Photo>>> fetchForTask(String taskId) {
    return guard(() async {
      final photos = <Photo>[];
      while (true) {
        final rows = await _client
            .from('photo')
            .select()
            .eq('task_id', taskId)
            .order('created_at', ascending: false)
            .order('id')
            .range(photos.length, photos.length + _pageSize - 1);
        photos.addAll(rows.map(Photo.fromJson));
        if (rows.length < _pageSize) return photos;
      }
    });
  }

  Future<Result<String>> createSignedUrl(String storagePath) => guard(
    () => _client.storage.from('photos').createSignedUrl(storagePath, 3600),
  );

  Future<Result<Photo>> uploadTaskPhoto(
    String projectId,
    String taskId,
    Uint8List bytes,
  ) {
    return guard(() async {
      if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
        throw ArgumentError('Expected a non-empty JPEG up to 5 MiB');
      }
      final id = const Uuid().v4();
      final path = '$projectId/tasks/$id.jpg';
      final bucket = _client.storage.from('photos');
      await bucket.uploadBinary(
        path,
        bytes,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          upsert: false,
        ),
      );
      try {
        final row = await _client
            .from('photo')
            .insert({'id': id, 'task_id': taskId, 'storage_path': path})
            .select()
            .single();
        return Photo.fromJson(row);
      } catch (error) {
        // Only a definitive rejection justifies deleting the uploaded object.
        if (error is PostgrestException &&
            const {
              '42501',
              '23503',
              '23502',
              '23514',
              '22P02',
            }.contains(error.code)) {
          try {
            final removed = await bucket.remove([path]);
            if (removed.isEmpty) debugPrint('Photo cleanup unconfirmed: $path');
          } catch (cleanupError) {
            debugPrint('Photo cleanup failed for $path: $cleanupError');
          }
        } else {
          // A lost response can race a commit. An empty read is inconclusive.
          try {
            final row = await _client
                .from('photo')
                .select()
                .eq('id', id)
                .maybeSingle();
            if (row != null &&
                row['id'] == id &&
                row['task_id'] == taskId &&
                row['storage_path'] == path) {
              return Photo.fromJson(row);
            }
          } catch (lookupError) {
            debugPrint('Photo verification failed for $path: $lookupError');
          }
          debugPrint('Photo registration unconfirmed, retained $path');
        }
        rethrow;
      }
    });
  }
}
