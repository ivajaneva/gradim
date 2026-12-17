import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/project_phase.dart';

final phaseRepositoryProvider = Provider<PhaseRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return PhaseRepository(Supabase.instance.client);
});

class PhaseRepository {
  const PhaseRepository(this._client);

  final SupabaseClient _client;

  /// All phases in project order, including inactive phases and empty ones.
  Future<Result<List<ProjectPhase>>> fetchForProject(String projectId) {
    return guard(() async {
      final rows = await _client
          .from('project_phase')
          .select(
            'id, project_id, phase_id, sort_order, is_active, phase(name)',
          )
          .eq('project_id', projectId)
          .order('sort_order', ascending: true)
          .order('id', ascending: true);
      return rows.map(ProjectPhase.fromJson).toList();
    });
  }

  /// Require a returned row because RLS can silently exclude a phase.
  Future<Result<void>> setActive(String projectPhaseId, bool isActive) {
    return guard(() async {
      final row = await _client
          .from('project_phase')
          .update({'is_active': isActive})
          .eq('id', projectPhaseId)
          .select('id, is_active')
          .single();
      if (row['id'] != projectPhaseId || row['is_active'] != isActive) {
        throw StateError('Could not confirm project phase activation');
      }
    });
  }
}
