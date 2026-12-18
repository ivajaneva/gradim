import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/project_summary.dart';

/// Gives the same ProjectRepository to everyone who asks for it.
/// Rebuilt when the user changes, so nothing of the previous user remains.
final projectRepositoryProvider = Provider<ProjectRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return ProjectRepository(Supabase.instance.client);
});

/// Reads projects from the database.
class ProjectRepository {
  const ProjectRepository(this._client);

  final SupabaseClient _client;

  /// All projects the user can access, sorted by name.
  Future<Result<List<ProjectSummary>>> fetchSummaries() {
    return guard(() async {
      final rows = await _client
          .from('project_summary')
          .select()
          .order('name', ascending: true);
      final urls = await _signedUrls([
        for (final row in rows)
          if (row['image_path'] != null) row['image_path'] as String,
      ]);
      return [
        for (final row in rows)
          ProjectSummary.fromJson(row, imageUrl: urls[row['image_path']]),
      ];
    });
  }

  /// One project. [Failure.notFound] if it does not exist or the user
  /// cannot access it.
  Future<Result<ProjectSummary>> fetchSummary(String projectId) {
    return guard(() async {
      final row = await _client
          .from('project_summary')
          .select()
          .eq('project_id', projectId)
          .single();
      return ProjectSummary.fromJson(row);
    });
  }

  /// Links for all cover photos with one request, valid for one hour.
  /// A missing file gets no link.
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
