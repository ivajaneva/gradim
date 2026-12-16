import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/ui/work_plan/work_plan_screen.dart';

import '../../fakes/fake_phase_repository.dart';
import '../../fakes/fake_task_repository.dart';

ProjectPhase _phase(String id, {bool active = true}) => ProjectPhase(
  id: id,
  projectId: 'a',
  phaseId: 'catalogue-$id',
  name: 'Phase $id',
  sortOrder: 1,
  isActive: active,
);

TaskSummary _task(
  String id,
  String phase, {
  bool completed = false,
  TaskStatus? status,
  String? contractor,
  double? price,
}) => TaskSummary(
  taskId: id,
  projectId: 'a',
  projectPhaseId: phase,
  scope: TaskScope.apartments,
  activity: 'Tiling',
  status: status ?? (completed ? TaskStatus.completed : TaskStatus.inProgress),
  contractorName: contractor,
  agreedPrice: price,
  title: 'Task $id',
  isOverdue: false,
  apartmentLabels: const ['1', '2', '3'],
);

void main() {
  late FakePhaseRepository phases;
  late FakeTaskRepository tasks;

  setUp(() {
    phases = FakePhaseRepository();
    tasks = FakeTaskRepository();

    phases.projects['a'] = Success([
      _phase('one'),
      _phase('two'),
      _phase('three', active: false),
    ]);

    tasks.projects['a'] = Success([
      _task('first', 'one', completed: true),
      _task('second', 'one'),
      _task('hidden', 'three'),
    ]);
  });

  Future<void> pumpScreen(
    WidgetTester tester, {
    String? projectName = 'Test project',
    Future<bool?> Function()? onAddTask,
    Future<bool?> Function(String)? onOpenTask,
    bool settle = true,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          phaseRepositoryProvider.overrideWithValue(phases),
          taskRepositoryProvider.overrideWithValue(tasks),
        ],
        child: MaterialApp(
          home: WorkPlanScreen(
            projectId: 'a',
            projectName: projectName,
            onAddTask: onAddTask,
            onOpenTask: onOpenTask,
          ),
        ),
      ),
    );

    if (settle) {
      await tester.pumpAndSettle();
    }
  }

  Future<void> openManagePhases(WidgetTester tester) async {
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Manage phases'));
    await tester.pumpAndSettle();
  }

  Future<void> closeManagePhases(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
  }

  Finder phaseSwitch(String id) => find.byKey(ValueKey('manage-phase-$id'));

  testWidgets('shows a loading indicator', (tester) async {
    await pumpScreen(tester, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
  });

  testWidgets('shows active phases, tasks and progress counts in order', (
    tester,
  ) async {
    await pumpScreen(tester);

    expect(find.text('Work plan'), findsOneWidget);
    expect(find.text('Test project · 2 tasks'), findsOneWidget);

    expect(find.text('Phase one'), findsOneWidget);
    expect(find.text('Phase two'), findsOneWidget);
    expect(find.text('Phase three'), findsNothing);

    expect(find.text('Task first'), findsOneWidget);
    expect(find.text('Task second'), findsOneWidget);
    expect(find.text('Task hidden'), findsNothing);

    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('0/0'), findsOneWidget);

    expect(find.byTooltip('Completed'), findsOneWidget);
    expect(find.byTooltip('In progress'), findsOneWidget);

    expect(
      tester.getTopLeft(find.text('Phase one')).dy,
      lessThan(tester.getTopLeft(find.text('Phase two')).dy),
    );

    final emptyPhase = tester.widget<ExpansionTile>(
      find.byKey(const PageStorageKey('two')),
    );

    expect(emptyPhase.initiallyExpanded, isFalse);
  });

  testWidgets('shows an error and retries loading', (tester) async {
    phases.projects['a'] = const Failed(Failure.noConnection);

    await pumpScreen(tester);

    expect(find.text('No connection to the server.'), findsOneWidget);

    phases.projects['a'] = Success([_phase('one')]);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Phase one'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets(
    'completed and empty phases start closed, unfinished phases start open',
    (tester) async {
      phases.projects['a'] = Success([
        _phase('one'),
        _phase('two'),
        _phase('three'),
      ]);
      tasks.projects['a'] = Success([
        _task('done', 'one', completed: true),
        _task('todo', 'three', status: TaskStatus.notStarted),
      ]);
      await pumpScreen(tester);

      expect(find.text('1/1'), findsOneWidget);
      expect(find.text('Task done'), findsNothing);
      expect(find.text('0/0'), findsOneWidget);
      expect(find.text('Task todo'), findsOneWidget);
      expect(find.byTooltip('Not started'), findsOneWidget);
      expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
      expect(
        tester.getSize(find.widgetWithText(ListTile, 'Task todo')).height,
        greaterThanOrEqualTo(kMinInteractiveDimension),
      );
    },
  );

  testWidgets('manual expansion and collapse survive a plan reload', (
    tester,
  ) async {
    tasks.projects['a'] = Success([
      _task('done', 'one', completed: true),
      _task('unfinished', 'two'),
    ]);
    await pumpScreen(
      tester,
      onAddTask: () async {
        tasks.projects['a'] = Success([
          _task('done', 'one', completed: true),
          _task('unfinished', 'two'),
          _task('new', 'two'),
        ]);
        return true;
      },
    );
    await tester.tap(find.text('Phase one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phase two'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();

    expect(find.text('0/2'), findsOneWidget);
    expect(find.text('Task done'), findsOneWidget);
    expect(find.text('Task unfinished'), findsNothing);
    expect(find.text('Task new'), findsNothing);
  });

  testWidgets('shows contractor, grouped prices and distinct task indicators', (
    tester,
  ) async {
    tasks.projects['a'] = Success([
      _task('first', 'one', completed: true, contractor: 'Ana', price: 3900000),
      _task('second', 'one', price: 150000.50),
    ]);
    await pumpScreen(tester);

    expect(find.text('Ana'), findsOneWidget);
    expect(find.text('3.900.000'), findsOneWidget);
    expect(find.text('150.000,50'), findsOneWidget);
    expect(find.byIcon(Icons.circle), findsOneWidget);
    expect(find.byIcon(Icons.contrast), findsOneWidget);
  });

  testWidgets('phase management includes active and inactive phases', (
    tester,
  ) async {
    await pumpScreen(tester);
    await openManagePhases(tester);

    expect(find.byType(SwitchListTile), findsNWidgets(3));

    expect(tester.widget<SwitchListTile>(phaseSwitch('one')).value, isTrue);

    expect(tester.widget<SwitchListTile>(phaseSwitch('three')).value, isFalse);

    expect(
      find.descendant(of: phaseSwitch('one'), matching: find.text('1/2')),
      findsOneWidget,
    );
    expect(
      tester.getSize(phaseSwitch('one')).height,
      greaterThanOrEqualTo(kMinInteractiveDimension),
    );
  });

  testWidgets('an empty phase is deactivated without confirmation', (
    tester,
  ) async {
    await pumpScreen(tester);
    await openManagePhases(tester);
    await tester.tap(phaseSwitch('two'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(phases.updates, [('two', false)]);
    await closeManagePhases(tester);
    expect(find.text('Phase two'), findsNothing);
  });

  testWidgets('a pending save keeps the sheet open and reports a failure', (
    tester,
  ) async {
    final gate = phases.updateGate = Completer<void>();
    phases.updateResult = const Failed(Failure.noConnection);
    await pumpScreen(tester);
    await openManagePhases(tester);
    await tester.tap(phaseSwitch('one'));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(phases.updates, isEmpty);

    await tester.tap(find.text('Deactivate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.widget<SwitchListTile>(phaseSwitch('two')).onChanged, isNull);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.close))
          .onPressed,
      isNull,
    );

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.drag(find.text('Manage phases'), const Offset(0, 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SwitchListTile), findsNWidgets(3));
    expect(phases.updates, [('one', false)]);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('No connection to the server.'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(phaseSwitch('one')).value, isTrue);
    expect(
      tester.widget<SwitchListTile>(phaseSwitch('two')).onChanged,
      isNotNull,
    );
    await closeManagePhases(tester);
  });

  testWidgets('confirming deactivation hides a populated phase', (
    tester,
  ) async {
    await pumpScreen(tester);
    await openManagePhases(tester);

    await tester.tap(phaseSwitch('one'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Deactivate phase?'), findsOneWidget);
    expect(phases.updates, isEmpty);

    await tester.tap(find.text('Deactivate'));
    await tester.pumpAndSettle();

    expect(phases.updates, [('one', false)]);

    expect(tester.widget<SwitchListTile>(phaseSwitch('one')).value, isFalse);

    await closeManagePhases(tester);

    expect(find.text('Phase one'), findsNothing);
    expect(find.text('Task first'), findsNothing);
    expect(find.text('Task second'), findsNothing);
    expect(find.text('Phase two'), findsOneWidget);
    expect(find.text('Test project · 0 tasks'), findsOneWidget);
  });

  testWidgets('cancelling deactivation keeps the phase unchanged', (
    tester,
  ) async {
    await pumpScreen(tester);
    await openManagePhases(tester);

    await tester.tap(phaseSwitch('one'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(phases.updates, isEmpty);

    expect(tester.widget<SwitchListTile>(phaseSwitch('one')).value, isTrue);

    await closeManagePhases(tester);

    expect(find.text('Task first'), findsOneWidget);
    expect(find.text('Task second'), findsOneWidget);
  });

  testWidgets('activating an inactive phase restores its tasks', (
    tester,
  ) async {
    await pumpScreen(tester);
    await openManagePhases(tester);

    await tester.tap(phaseSwitch('three'));
    await tester.pumpAndSettle();

    expect(phases.updates, [('three', true)]);

    await closeManagePhases(tester);

    expect(find.text('Phase three'), findsOneWidget);
    expect(find.text('Task hidden'), findsOneWidget);
    expect(find.text('Test project · 3 tasks'), findsOneWidget);
  });

  testWidgets('a failed phase update displays an error and keeps its value', (
    tester,
  ) async {
    phases.updateResult = const Failed(Failure.noPermission);

    await pumpScreen(tester);
    await openManagePhases(tester);

    await tester.tap(phaseSwitch('two'));
    await tester.pumpAndSettle();

    expect(phases.updates, [('two', false)]);

    expect(
      find.text('You do not have permission to see this.'),
      findsOneWidget,
    );

    expect(tester.widget<SwitchListTile>(phaseSwitch('two')).value, isTrue);

    await closeManagePhases(tester);

    expect(find.text('Phase two'), findsOneWidget);
  });

  testWidgets(
    'phase management remains available when all phases are inactive',
    (tester) async {
      phases.projects['a'] = Success([
        _phase('one', active: false),
        _phase('two', active: false),
      ]);

      await pumpScreen(tester);

      expect(find.text('No active phases.'), findsOneWidget);

      await openManagePhases(tester);

      expect(find.byType(SwitchListTile), findsNWidgets(2));

      await tester.tap(phaseSwitch('one'));
      await tester.pumpAndSettle();

      await closeManagePhases(tester);

      expect(find.text('Phase one'), findsOneWidget);
      expect(find.text('Task first'), findsOneWidget);
    },
  );

  testWidgets('add task callback reloads the plan after creation', (
    tester,
  ) async {
    var calls = 0;

    await pumpScreen(
      tester,
      onAddTask: () async {
        calls++;

        tasks.projects['a'] = Success([
          _task('first', 'one', completed: true),
          _task('second', 'one'),
          _task('new', 'one'),
        ]);

        return true;
      },
    );

    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(find.text('Task new'), findsOneWidget);
    expect(find.text('Test project · 3 tasks'), findsOneWidget);
  });

  testWidgets('opening a task passes its ID and reloads after a change', (
    tester,
  ) async {
    String? openedTaskId;

    await pumpScreen(
      tester,
      onOpenTask: (taskId) async {
        openedTaskId = taskId;

        tasks.projects['a'] = Success([
          _task('first', 'one', completed: true),
          _task('second', 'one', completed: true),
        ]);

        return true;
      },
    );

    await tester.tap(find.text('Task second'));
    await tester.pumpAndSettle();

    expect(openedTaskId, 'second');
    expect(find.text('2/2'), findsOneWidget);
  });

  testWidgets('a cancelled task action does not reload the plan', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      onAddTask: () async {
        tasks.projects['a'] = Success([_task('new', 'one')]);

        return false;
      },
    );

    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();

    expect(find.text('Task new'), findsNothing);
    expect(find.text('Task first'), findsOneWidget);
  });

  testWidgets('missing navigation callbacks and project name are handled', (
    tester,
  ) async {
    await pumpScreen(tester, projectName: null);

    expect(find.text('2 tasks'), findsOneWidget);

    final addButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.add_circle),
    );

    expect(addButton.onPressed, isNull);

    final taskTile = tester.widget<ListTile>(
      find.ancestor(
        of: find.text('Task first'),
        matching: find.byType(ListTile),
      ),
    );

    expect(taskTile.onTap, isNull);
  });
}
