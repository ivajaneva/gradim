import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/project_phase.dart';
import '../../models/task_summary.dart';
import '../../repositories/phase_repository.dart';
import '../../repositories/task_repository.dart';

/// One project phase and its tasks in repository order.
class PhaseGroup {
  PhaseGroup(this.phase, List<TaskSummary> tasks)
    : tasks = List.unmodifiable(tasks);

  final ProjectPhase phase;
  final List<TaskSummary> tasks;

  int get totalCount => tasks.length;
  int get completedCount => tasks.where((task) => task.isCompleted).length;

  PhaseGroup _withActive(bool isActive) => PhaseGroup(
    ProjectPhase(
      id: phase.id,
      projectId: phase.projectId,
      phaseId: phase.phaseId,
      name: phase.name,
      sortOrder: phase.sortOrder,
      isActive: isActive,
    ),
    tasks,
  );
}

class WorkPlanState {
  WorkPlanState(Iterable<PhaseGroup> phases)
    : allPhases = List.unmodifiable(phases);

  /// Phase management also needs inactive phases and their tasks.
  final List<PhaseGroup> allPhases;

  List<PhaseGroup> get activePhases =>
      List.unmodifiable(allPhases.where((group) => group.phase.isActive));

  int get totalTaskCount =>
      activePhases.fold(0, (count, group) => count + group.totalCount);
}

final workPlanViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<WorkPlanViewModel, Result<WorkPlanState>, String>(
      WorkPlanViewModel.new,
    );

class WorkPlanViewModel extends AsyncNotifier<Result<WorkPlanState>> {
  WorkPlanViewModel(this._projectId);

  final String _projectId;
  final _pendingPhases = <String>{};

  @override
  Future<Result<WorkPlanState>> build() {
    _pendingPhases.clear();
    return _load(
      ref.watch(phaseRepositoryProvider),
      ref.watch(taskRepositoryProvider),
    );
  }

  Future<Result<WorkPlanState>> _load(
    PhaseRepository phases,
    TaskRepository tasks,
  ) async {
    final (phaseResult, taskResult) = await (
      phases.fetchForProject(_projectId),
      tasks.fetchForProject(_projectId),
    ).wait;
    if (phaseResult case Failed(:final failure)) return Failed(failure);
    if (taskResult case Failed(:final failure)) return Failed(failure);

    final byPhase = <String, List<TaskSummary>>{};
    for (final task in (taskResult as Success<List<TaskSummary>>).value) {
      (byPhase[task.projectPhaseId] ??= []).add(task);
    }
    // Start from phases so a new project still has a plan with empty groups.
    final groups = (phaseResult as Success<List<ProjectPhase>>).value.map(
      (phase) => PhaseGroup(phase, byPhase[phase.id] ?? const []),
    );
    return Success(WorkPlanState(groups));
  }

  /// Avoid replacing a confirmed change with a read started during the write.
  Future<void> reload() async {
    if (state.isLoading || _pendingPhases.isNotEmpty) return;
    final currentRef = ref;
    state = const AsyncLoading();
    final result = await _load(
      ref.read(phaseRepositoryProvider),
      ref.read(taskRepositoryProvider),
    );
    if (currentRef.mounted) state = AsyncData(result);
  }

  /// Return write errors to the caller while keeping the plan on screen.
  Future<Result<void>> setActive(String projectPhaseId, bool isActive) async {
    if (state.isLoading || _pendingPhases.contains(projectPhaseId)) {
      return const Failed(Failure.conflict);
    }
    final plan = state.value;
    if (plan is! Success<WorkPlanState> ||
        !plan.value.allPhases.any(
          (group) => group.phase.id == projectPhaseId,
        )) {
      return const Failed(Failure.notFound);
    }

    final currentRef = ref;
    _pendingPhases.add(projectPhaseId);
    try {
      final result = await ref
          .read(phaseRepositoryProvider)
          .setActive(projectPhaseId, isActive);
      if (!currentRef.mounted || result is Failed<void>) return result;

      // Another phase may have changed while this request was in flight.
      final latest = state.requireValue as Success<WorkPlanState>;
      final groups = latest.value.allPhases.map(
        (group) => group.phase.id == projectPhaseId
            ? group._withActive(isActive)
            : group,
      );
      state = AsyncData(Success(WorkPlanState(groups)));
      return result;
    } finally {
      if (currentRef.mounted) _pendingPhases.remove(projectPhaseId);
    }
  }
}
