import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/new_task.dart';
import '../models/task_summary.dart';

final taskRepositoryProvider = Provider<TaskRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return TaskRepository(Supabase.instance.client);
});

class TaskRepository {
  const TaskRepository(this._client);

  final SupabaseClient _client;
  static const _pageSize = 1000;

  Future<Result<String>> create(NewTask task) {
    return guard(
      () => _client.rpc<String>(
        'create_task',
        params: {
          'p_project_phase_id': task.projectPhaseId,
          'p_activity': task.activity,
          'p_scope': task.scope.name,
          'p_floor_id': task.floorId,
          'p_apartment_ids': task.apartmentIds,
          'p_room_type_id': task.roomTypeId,
          'p_contractor_id': task.contractorId,
          'p_agreed_price': task.agreedPrice,
          'p_due_date': task.dueDate?.toIso8601String().split('T').first,
        },
      ),
    );
  }

  /// All project tasks, including those in inactive phases.
  Future<Result<List<TaskSummary>>> fetchForProject(String projectId) {
    return guard(() async {
      final tasks = <TaskSummary>[];
      while (true) {
        final rows = await _client
            .from('task_overview')
            .select(
              'task_id, project_id, project_phase_id, phase_name, scope, '
              'floor_id, floor_label, room_type_id, room_type_name, '
              'contractor_id, contractor_name, contractor_trade, contractor_phone, '
              'activity, status, due_date, agreed_price, title, is_overdue, '
              'apartment_labels',
            )
            .eq('project_id', projectId)
            .order('task_id', ascending: true)
            .range(tasks.length, tasks.length + _pageSize - 1);
        tasks.addAll(rows.map(TaskSummary.fromJson));
        if (rows.length < _pageSize) return tasks;
      }
    });
  }
}
