import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../../repositories/defect_repository.dart';

/// Open (not resolved) defects of one task, for the task details (06).
final taskDefectsViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<TaskDefectsViewModel, Result<List<DefectSummary>>, String>(
      TaskDefectsViewModel.new,
    );

class TaskDefectsViewModel extends AsyncNotifier<Result<List<DefectSummary>>> {
  TaskDefectsViewModel(this._taskId);

  final String _taskId;

  @override
  Future<Result<List<DefectSummary>>> build() async {
    final result = await ref
        .watch(defectRepositoryProvider)
        .fetchAll(taskId: _taskId);
    return switch (result) {
      Success(:final value) => Success(
        List.unmodifiable(value.where((d) => d.isActive)),
      ),
      Failed(:final failure) => Failed(failure),
    };
  }
}
