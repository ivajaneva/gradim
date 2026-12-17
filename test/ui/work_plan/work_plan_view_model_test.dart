import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/ui/work_plan/work_plan_view_model.dart';

import '../../fakes/fake_phase_repository.dart';
import '../../fakes/fake_task_repository.dart';

ProjectPhase _phase(String id, {String project = 'a', bool active = true}) =>
    ProjectPhase(
      id: id,
      projectId: project,
      phaseId: 'catalogue-$id',
      name: 'Phase $id',
      sortOrder: 1,
      isActive: active,
    );

TaskSummary _task(String id, String phase, {bool completed = false}) =>
    TaskSummary(
      taskId: id,
      projectId: 'a',
      projectPhaseId: phase,
      scope: TaskScope.apartments,
      activity: 'Tiling',
      status: completed ? TaskStatus.completed : TaskStatus.inProgress,
      title: '3 apartments · Bathroom – Tiling',
      isOverdue: false,
      apartmentLabels: const ['1', '2', '3'],
    );

void main() {
  late FakePhaseRepository phases;
  late FakeTaskRepository tasks;
  late ProviderContainer container;
  final provider = workPlanViewModelProvider('a');

  setUp(() {
    phases = FakePhaseRepository();
    tasks = FakeTaskRepository();
    container = ProviderContainer.test(
      overrides: [
        phaseRepositoryProvider.overrideWithValue(phases),
        taskRepositoryProvider.overrideWithValue(tasks),
      ],
    );
  });

  WorkPlanState plan() =>
      (container.read(provider).requireValue as Success<WorkPlanState>).value;

  Future<WorkPlanViewModel> load() async {
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  test(
    'groups by project phase, preserving order, task IDs and empty phases',
    () async {
      phases.projects['a'] = Success([
        _phase('z'),
        _phase('a'),
        _phase('b', active: false),
      ]);
      final first = _task('second-id', 'z', completed: true);
      final second = _task('first-id', 'z');
      tasks.projects['a'] = Success([first, _task('hidden', 'b'), second]);
      await load();

      final state = plan();
      expect(state.allPhases.map((group) => group.phase.id), ['z', 'a', 'b']);
      expect(state.activePhases.map((group) => group.phase.id), ['z', 'a']);
      final group = state.allPhases.first;
      expect(group.tasks, [first, second]);
      expect(group.completedCount, 1);
      expect(group.totalCount, 2);
      expect(state.allPhases[1].tasks, isEmpty);
      expect(state.allPhases.last.totalCount, 1);
      expect(state.totalTaskCount, 2);
    },
  );

  test('a project without phases has an empty plan', () async {
    await load();
    expect(plan().allPhases, isEmpty);
    expect(plan().activePhases, isEmpty);
    expect(plan().totalTaskCount, 0);
  });

  test('a new project keeps every empty phase with zero counts', () async {
    phases.projects['a'] = Success([_phase('one'), _phase('two')]);
    await load();
    expect(plan().activePhases, hasLength(2));
    for (final group in plan().activePhases) {
      expect(group.totalCount, 0);
      expect(group.completedCount, 0);
    }
    expect(plan().totalTaskCount, 0);
  });

  test('group and state collections cannot be mutated through aliases', () {
    final source = [_task('1', 'p')];
    final groups = [PhaseGroup(_phase('p'), source)];
    final state = WorkPlanState(groups);
    source.clear();
    groups.clear();
    expect(state.totalTaskCount, 1);
    expect(state.allPhases.clear, throwsUnsupportedError);
    expect(state.activePhases.clear, throwsUnsupportedError);
    expect(state.allPhases.single.tasks.clear, throwsUnsupportedError);
  });

  test(
    'deactivation and reactivation preserve tasks and earlier snapshots',
    () async {
      phases.projects['a'] = Success([_phase('p')]);
      final task = _task('1', 'p', completed: true);
      tasks.projects['a'] = Success([task]);
      final vm = await load();
      final before = plan();

      expect(await vm.setActive('p', false), isA<Success<void>>());
      expect(plan().activePhases, isEmpty);
      expect(plan().totalTaskCount, 0);
      expect(plan().allPhases.single.tasks.single, same(task));
      expect(before.totalTaskCount, 1);
      expect(await vm.setActive('p', true), isA<Success<void>>());
      expect(plan().activePhases.single.completedCount, 1);
      expect(plan().totalTaskCount, 1);
      expect(phases.updates, [('p', false), ('p', true)]);
    },
  );

  test('a failed write keeps the previous plan and allows retry', () async {
    phases.projects['a'] = Success([_phase('p')]);
    phases.updateResult = const Failed(Failure.noPermission);
    final vm = await load();
    final before = plan();
    final result = await vm.setActive('p', false);
    expect((result as Failed<void>).failure, Failure.noPermission);
    expect(plan(), same(before));
    phases.updateResult = const Success(null);
    await vm.setActive('p', false);
    expect(plan().activePhases, isEmpty);
  });

  for (final failPhases in [true, false]) {
    final source = failPhases ? 'phase' : 'task';
    test('reports a $source load failure and retries both reads', () async {
      if (failPhases) {
        phases.projects['a'] = const Failed(Failure.noConnection);
      } else {
        tasks.projects['a'] = const Failed(Failure.noConnection);
      }
      final vm = await load();
      final result = container.read(provider).requireValue;
      expect((result as Failed<WorkPlanState>).failure, Failure.noConnection);
      phases.projects['a'] = Success([_phase('p')]);
      tasks.projects['a'] = Success([_task('1', 'p')]);
      final retry = vm.reload();
      expect(container.read(provider).isLoading, isTrue);
      await retry;
      expect(plan().totalTaskCount, 1);
    });
  }

  test(
    'project providers keep independent state and reject unrelated phases',
    () async {
      phases.projects['a'] = Success([_phase('p')]);
      phases.projects['b'] = Success([_phase('other', project: 'b')]);
      tasks.projects['a'] = Success([_task('1', 'p')]);
      final vm = await load();
      final other = workPlanViewModelProvider('b');
      container.listen(other, (_, _) {});
      await container.read(other.future);
      final rejected = await vm.setActive('other', false);
      expect((rejected as Failed<void>).failure, Failure.notFound);
      expect(phases.updates, isEmpty);
      await vm.setActive('p', false);
      final otherPlan =
          (container.read(other).requireValue as Success<WorkPlanState>).value;
      expect(otherPlan.activePhases.single.phase.id, 'other');
      expect(otherPlan.totalTaskCount, 0);
      expect(plan().activePhases, isEmpty);
    },
  );

  test(
    'pending changes are not optimistic and block conflicting writes',
    () async {
      phases.projects['a'] = Success([_phase('p')]);
      final vm = await load();
      final before = plan();
      final gate = phases.updateGate = Completer<void>();
      final pending = vm.setActive('p', false);
      final repeated = await vm.setActive('p', true);
      expect((repeated as Failed<void>).failure, Failure.conflict);
      expect(phases.updates, [('p', false)]);
      expect(plan(), same(before));
      gate.complete();
      await pending;
      expect(plan().activePhases, isEmpty);
    },
  );

  test('changes to different phases can finish in either order', () async {
    phases.projects['a'] = Success([_phase('p'), _phase('q')]);
    final vm = await load();
    final gate = phases.updateGate = Completer<void>();
    final pending = vm.setActive('p', false);
    phases.updateGate = null;
    await vm.setActive('q', false);
    expect(plan().activePhases.single.phase.id, 'p');
    gate.complete();
    await pending;
    expect(plan().activePhases, isEmpty);
  });

  test(
    'a write from an earlier session cannot replace a rebuilt plan',
    () async {
      phases.projects['a'] = Success([_phase('p')]);
      final vm = await load();
      final gate = phases.updateGate = Completer<void>();
      final pending = vm.setActive('p', false);
      // A session change rebuilds the watched repository providers.
      final nextPhases = FakePhaseRepository();
      nextPhases.projects['a'] = Success([_phase('p'), _phase('new')]);
      container.updateOverrides([
        phaseRepositoryProvider.overrideWithValue(nextPhases),
        taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
      ]);
      await container.read(provider.future);
      final rebuilt = plan();
      expect(rebuilt.activePhases.map((group) => group.phase.id), ['p', 'new']);
      gate.complete();
      await pending;
      expect(plan(), same(rebuilt));
    },
  );
}
