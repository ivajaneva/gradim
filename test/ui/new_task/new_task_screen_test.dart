import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/gradim_app.dart';
import 'package:gradim/app/router.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/apartment.dart';
import 'package:gradim/models/building_floor.dart';
import 'package:gradim/models/contractor.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/models/room_type.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/building_repository.dart';
import 'package:gradim/repositories/contractor_repository.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:gradim/repositories/room_type_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/ui/new_task/new_task_screen.dart';
import 'package:gradim/ui/work_plan/work_plan_screen.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_building_repository.dart';
import '../../fakes/fake_contractor_repository.dart';
import '../../fakes/fake_phase_repository.dart';
import '../../fakes/fake_room_type_repository.dart';
import '../../fakes/fake_task_repository.dart';

void main() {
  late FakePhaseRepository phases;
  late FakeTaskRepository tasks;
  late FakeContractorRepository contractors;
  late FakeBuildingRepository building;

  setUp(() {
    phases = FakePhaseRepository();
    phases.projects['p'] = const Success([
      ProjectPhase(
        id: 'phase',
        projectId: 'p',
        phaseId: 'catalogue',
        name: 'Finishes',
        sortOrder: 1,
        isActive: true,
      ),
      ProjectPhase(
        id: 'off',
        projectId: 'p',
        phaseId: 'other',
        name: 'Hidden phase',
        sortOrder: 2,
        isActive: false,
      ),
    ]);
    tasks = FakeTaskRepository();
    contractors = FakeContractorRepository();
    building = FakeBuildingRepository();
    building.floors['p'] = const Success([
      BuildingFloor(
        id: 'floor-1',
        projectId: 'p',
        label: '1st floor',
        sortOrder: 1,
      ),
      BuildingFloor(
        id: 'floor-2',
        projectId: 'p',
        label: '2nd floor',
        sortOrder: 2,
      ),
    ]);
    building.apartments['p'] = const Success([
      Apartment(id: 'a', floorId: 'floor-1', label: '9'),
      Apartment(id: 'b', floorId: 'floor-2', label: '12'),
    ]);
  });

  Future<void> pump(
    WidgetTester tester, {
    bool router = false,
    double width = 390,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final rooms = FakeRoomTypeRepository()
      ..result = const Success([
        RoomType(id: 'room', name: 'Bathroom', isCommon: false),
      ]);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(signedInAs: 'director-id'),
          ),
          phaseRepositoryProvider.overrideWithValue(phases),
          buildingRepositoryProvider.overrideWithValue(building),
          contractorRepositoryProvider.overrideWithValue(contractors),
          roomTypeRepositoryProvider.overrideWithValue(rooms),
          taskRepositoryProvider.overrideWithValue(tasks),
        ],
        child: router
            ? const GradimApp()
            : const MaterialApp(home: NewTaskScreen(projectId: 'p')),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final text = find.text(label).last;
    final dropdown = find.ancestor(
      of: text,
      matching: find.byType(DropdownButton<String>),
    );
    final target = dropdown.evaluate().isEmpty ? text : dropdown;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester) async {
    await tap(tester, 'Select phase');
    expect(find.text('Hidden phase'), findsNothing);
    await tap(tester, 'Finishes');
    await tester.enterText(find.byType(TextFormField).first, 'Tiling');
    await tester.pumpAndSettle();
  }

  testWidgets('load error retries without leaving the screen', (tester) async {
    building.apartments['p'] = const Failed(Failure.noConnection);
    await pump(tester);
    expect(find.textContaining('No connection'), findsOneWidget);
    building.apartments['p'] = const Success([]);
    await tap(tester, 'Retry');
    expect(find.text('Select phase'), findsOneWidget);
  });

  testWidgets('required fields and invalid prices prevent submission', (
    tester,
  ) async {
    await pump(tester);
    await tap(tester, 'Save task');
    expect(find.text('Select a phase.'), findsOneWidget);
    expect(find.text('Enter an activity.'), findsOneWidget);
    await tap(tester, 'Floor');
    expect(find.text('Select a floor.'), findsOneWidget);
    await tap(tester, 'Apartments');
    expect(find.text('Select at least one apartment.'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).last, '-2');
    await tester.pumpAndSettle();
    expect(find.textContaining('non-negative'), findsOneWidget);
    expect(tasks.created, isEmpty);
  });

  testWidgets('floor and multi-floor chips update the generated title', (
    tester,
  ) async {
    await pump(tester);
    await fill(tester);
    expect(find.text('Entire building – Tiling'), findsOneWidget);
    await tap(tester, 'Floor');
    await tap(tester, 'Select floor');
    await tap(tester, '2nd floor');
    await tap(tester, 'Bathroom');
    expect(find.text('2nd floor · Bathroom – Tiling'), findsOneWidget);
    await tap(tester, 'Apartments');
    expect(find.text('Apartments not specified – Tiling'), findsOneWidget);
    await tap(tester, '2nd floor');
    await tap(tester, '12');
    await tap(tester, '9');
    expect(find.text('Apartments 9, 12 · Bathroom – Tiling'), findsOneWidget);
    await tap(tester, 'All');
    await tap(tester, '9');
    expect(find.text('Apartment 12 – Tiling'), findsOneWidget);
  });

  testWidgets(
    'collapsed floors retain selections and show only nonzero counts',
    (tester) async {
      await pump(tester, width: 320);
      await tap(tester, 'Apartments');
      expect(find.text('Select apartments *'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('12'), findsNothing);
      expect(find.textContaining('selected'), findsNothing);
      await tap(tester, '9');
      await tap(tester, '1st floor');
      expect(find.text('9'), findsNothing);
      await tap(tester, '2nd floor');
      await tap(tester, '12');
      await tap(tester, '2nd floor');
      expect(find.text('1 selected'), findsNWidgets(2));
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Apartments 9, 12'), findsOneWidget);
      await tap(tester, '1st floor');
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, '9'))
            .selected,
        isTrue,
      );
      await tap(tester, '9');
      expect(find.text('Apartment 12'), findsOneWidget);
      expect(find.text('2 selected'), findsNothing);
      expect(find.text('0 selected'), findsNothing);
    },
  );

  testWidgets(
    'contractor search filters names locally and allows clearing the selection',
    (tester) async {
      contractors.result = const Success([
        Contractor(id: 'a', name: 'Alex Works', trade: 'Tiler'),
        Contractor(id: 'b', name: 'Bea', trade: 'Electrician'),
      ]);
      await pump(tester, width: 320);
      await fill(tester);
      await tap(tester, 'Unassigned');
      final search = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      expect(find.text('Electrician'), findsOneWidget);
      await tester.enterText(search, 'Tiler');
      await tester.pumpAndSettle();
      expect(find.text('No matching contractors.'), findsOneWidget);
      await tester.enterText(search, 'lEX');
      await tester.pumpAndSettle();
      expect(find.text('Bea'), findsNothing);
      expect(find.text('Tiler'), findsOneWidget);
      await tap(tester, 'Alex Works');
      expect(find.text('Alex Works · Tiler'), findsOneWidget);
      await tap(tester, 'Alex Works · Tiler');
      await tap(tester, 'Unassigned');
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Unassigned'), findsOneWidget);
      expect(find.text('Entire building – Tiling'), findsOneWidget);
      expect(contractors.created, isEmpty);
    },
  );

  testWidgets(
    'quick contractor form preserves inputs on failure and selects the saved contractor',
    (tester) async {
      await pump(tester);
      await fill(tester);
      final add = find.byTooltip('New contractor');
      await tester.ensureVisible(add);
      await tester.pumpAndSettle();
      await tester.tap(add);
      await tester.pumpAndSettle();
      expect(find.text('New contractor'), findsOneWidget);
      await tap(tester, 'Save contractor');
      expect(find.text('Enter a name or company name.'), findsOneWidget);
      expect(contractors.created, isEmpty);
      final fields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextField),
      );
      await tester.enterText(fields.first, ' \u0000 ');
      await tap(tester, 'Save contractor');
      expect(find.text('Enter a name or company name.'), findsOneWidget);
      expect(contractors.created, isEmpty);
      await tester.enterText(fields.first, 'Alex');
      await tester.enterText(fields.last, '0123');
      await tap(tester, 'Tiler');
      contractors.createResult = const Failed(Failure.noConnection);
      await tap(tester, 'Save contractor');
      expect(find.textContaining('No connection'), findsOneWidget);
      expect(find.text('Alex'), findsOneWidget);
      expect(find.text('0123'), findsOneWidget);
      contractors.createResult = const Success(
        Contractor(id: 'new', name: 'Alex', trade: 'Tiler'),
      );
      await tap(tester, 'Save contractor');
      expect(contractors.created.last, ('Alex', '0123', 'Tiler'));
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('Alex · Tiler'), findsOneWidget);
      expect(find.text('Entire building – Tiling'), findsOneWidget);
      tasks.createResult = const Failed(Failure.noPermission);
      await tap(tester, 'Save task');
      expect(tasks.created.single.contractorId, 'new');
    },
  );

  testWidgets(
    'small screen with keyboard can scroll, save and retry without losing values',
    (tester) async {
      await pump(tester, width: 320);
      await fill(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(tester.view.resetViewInsets);
      await tester.enterText(find.byType(TextFormField).last, '99,50');
      await tester.pumpAndSettle();
      tasks.createResult = const Failed(Failure.noConnection);
      await tap(tester, 'Save task');
      expect(find.textContaining('No connection'), findsOneWidget);
      expect(find.text('99,50'), findsOneWidget);
      expect(find.text('Entire building – Tiling'), findsOneWidget);
      expect(tasks.created.single.agreedPrice, 99.5);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('due date can be picked and cleared', (tester) async {
    await pump(tester);
    await tap(tester, 'Select');
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clear due date'));
    await tester.pumpAndSettle();
    expect(find.text('Select'), findsOneWidget);
  });

  testWidgets(
    'work plan opens the same project and reloads the stored title only after saving',
    (tester) async {
      await pump(tester, router: true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(GradimApp)),
        listen: false,
      );
      final router = container.read(routerProvider);
      router.go(AppRoutes.workPlan('p'), extra: 'Project P');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      final screen = tester.widget<NewTaskScreen>(find.byType(NewTaskScreen));
      expect(screen.projectId, 'p');
      expect(screen.projectName, 'Project P');
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tasks.created, isEmpty);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      await fill(tester);
      final gate = tasks.createGate = Completer<void>();
      final save = find.text('Save task');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tasks.created.single.projectPhaseId, 'phase');
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.byType(NewTaskScreen), findsOneWidget);
      tasks.projects['p'] = Success([
        TaskSummary(
          taskId: 'task-1',
          projectId: 'p',
          projectPhaseId: 'phase',
          scope: TaskScope.building,
          activity: 'Tiling',
          status: TaskStatus.notStarted,
          title: 'Stored task title',
          isOverdue: false,
          apartmentLabels: const [],
        ),
      ]);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(NewTaskScreen), findsNothing);
      expect(find.byType(WorkPlanScreen), findsOneWidget);
      expect(find.text('0/1'), findsOneWidget);
      if (find.text('Stored task title').evaluate().isEmpty) {
        await tap(tester, 'Finishes');
      }
      expect(find.text('Stored task title'), findsOneWidget);
    },
  );
}
