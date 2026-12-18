import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/apartment.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/building_repository.dart';
import 'package:gradim/repositories/defect_repository.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/services/photo_picker.dart';
import 'package:gradim/ui/new_defect/new_defect_screen.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../fakes/fake_building_repository.dart';
import '../../fakes/fake_defect_repository.dart';
import '../../fakes/fake_phase_repository.dart';
import '../../fakes/fake_task_repository.dart';

class _Picker implements PhotoPicker {
  @override
  Future<Uint8List?> pick(ImageSource source) async =>
      source == ImageSource.gallery
      ? img.encodeJpg(img.Image(width: 8, height: 8))
      : null;
}

TaskSummary _task(String id, String title, {String? contractor}) => TaskSummary(
  taskId: id,
  projectId: 'p',
  projectPhaseId: 'on',
  phaseName: 'Finishes',
  scope: TaskScope.building,
  contractorName: contractor,
  contractorTrade: contractor == null ? null : 'Tiler',
  contractorPhone: contractor == null ? null : '064 222 3344',
  activity: title,
  status: TaskStatus.inProgress,
  title: title,
  isOverdue: false,
  apartmentLabels: const [],
);

void main() {
  late FakeTaskRepository tasks;
  late FakePhaseRepository phases;
  late FakeBuildingRepository building;
  late FakeDefectRepository defects;

  setUp(() {
    tasks = FakeTaskRepository();
    tasks.projects['p'] = Success([
      _task('t1', 'Apartment 12 · Bathroom – Tiling', contractor: 'Jovan'),
      _task('t2', 'Entire building – Facade'),
    ]);
    phases = FakePhaseRepository();
    phases.projects['p'] = const Success([
      ProjectPhase(
        id: 'on',
        projectId: 'p',
        phaseId: 'c',
        sortOrder: 1,
        isActive: true,
      ),
    ]);
    building = FakeBuildingRepository();
    building.apartments['p'] = const Success([
      Apartment(id: 'a1', floorId: 'f', label: '11'),
      Apartment(id: 'a2', floorId: 'f', label: '12'),
    ]);
    defects = FakeDefectRepository();
    defects.coverage['t1'] = const Success({'a2'});
    defects.coverage['t2'] = const Success({'a1', 'a2'});
  });

  Future<void> pump(WidgetTester tester, {String? taskId}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          taskRepositoryProvider.overrideWithValue(tasks),
          phaseRepositoryProvider.overrideWithValue(phases),
          buildingRepositoryProvider.overrideWithValue(building),
          defectRepositoryProvider.overrideWithValue(defects),
          photoPickerProvider.overrideWithValue(_Picker()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    final saved = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => NewDefectScreen(
                          projectId: 'p',
                          taskId: taskId,
                          projectName: 'Liman 4',
                        ),
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(
                        context,
                      ).showSnackBar(SnackBar(content: Text('saved: $saved')));
                    }
                  },
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('opened from a task: task, apartment and contractor are filled', (
    tester,
  ) async {
    await pump(tester, taskId: 't1');

    expect(find.text('New defect'), findsOneWidget);
    expect(find.text('Liman 4'), findsOneWidget);
    expect(find.text('Apartment 12 · Bathroom – Tiling'), findsOneWidget);
    expect(find.text('Jovan · Tiler'), findsOneWidget);
    expect(find.text('064 222 3344'), findsOneWidget);
    // One apartment: nothing to choose.
    expect(find.text('Not specified'), findsNothing);
  });

  testWidgets('saves the defect with a photo and closes the form', (
    tester,
  ) async {
    await pump(tester, taskId: 't1');

    await tap(tester, find.text('Add photo'));
    await tap(tester, find.text('Gallery'));
    expect(find.byType(Image), findsOneWidget);
    await tap(tester, find.text('Critical'));
    await tester.enterText(find.byType(TextFormField), 'Tiles are not level.');
    await tap(tester, find.text('Save defect'));

    final (defect, photo) = defects.reports.single;
    expect(defect.taskId, 't1');
    expect(defect.apartmentId, 'a2');
    expect(defect.severity, DefectSeverity.critical);
    expect(defect.note, 'Tiles are not level.');
    expect(photo, isNotNull);
    expect(find.byType(NewDefectScreen), findsNothing);
    expect(find.text('saved: true'), findsOneWidget);
  });

  testWidgets('without a task and a description the form shows errors', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Select a task'), findsOneWidget);
    await tap(tester, find.text('Save defect'));

    expect(find.text('Select the task with the defect.'), findsOneWidget);
    expect(find.text('Describe the defect.'), findsOneWidget);
    expect(defects.reports, isEmpty);
  });

  testWidgets('a task is chosen from the list, then its apartment', (
    tester,
  ) async {
    await pump(tester);

    await tap(tester, find.text('Select a task'));
    await tester.enterText(find.byType(TextField).last, 'facade');
    await tester.pumpAndSettle();
    expect(find.text('Apartment 12 · Bathroom – Tiling'), findsNothing);
    await tap(tester, find.text('Entire building – Facade'));

    expect(find.text('No contractor on this task'), findsOneWidget);
    expect(find.text('Not specified'), findsOneWidget);
    await tap(tester, find.text('11'));
    await tester.enterText(find.byType(TextFormField), 'Crack');
    await tap(tester, find.text('Save defect'));

    expect(defects.reports.single.$1.taskId, 't2');
    expect(defects.reports.single.$1.apartmentId, 'a1');
    expect(defects.reports.single.$2, isNull);
  });

  testWidgets('a failed save keeps the form open with a message', (
    tester,
  ) async {
    defects.reportResult = const Failed(Failure.noConnection);
    await pump(tester, taskId: 't1');

    await tester.enterText(find.byType(TextFormField), 'Crack');
    await tap(tester, find.text('Save defect'));

    expect(find.byType(NewDefectScreen), findsOneWidget);
    expect(
      find.text('No connection to the server. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('back does nothing while the defect is saved', (tester) async {
    final gate = defects.reportGate = Completer();
    await pump(tester, taskId: 't1');

    await tester.enterText(find.byType(TextFormField), 'Crack');
    await tester.ensureVisible(find.text('Save defect'));
    await tester.tap(find.text('Save defect'));
    await tester.pump();
    await tester.pageBack();
    await tester.pump();
    expect(find.byType(NewDefectScreen), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(NewDefectScreen), findsNothing);
  });

  testWidgets('a load error can be retried', (tester) async {
    tasks.projects['p'] = const Failed(Failure.noConnection);
    await pump(tester);
    expect(
      find.text('No connection to the server. Try again.'),
      findsOneWidget,
    );

    tasks.projects['p'] = Success([_task('t1', 'Tiling')]);
    await tap(tester, find.text('Retry'));
    expect(find.text('Select a task'), findsOneWidget);
  });

  testWidgets('a project without tasks explains why', (tester) async {
    tasks.projects['p'] = const Success([]);
    await pump(tester);
    expect(find.text('No tasks yet.'), findsOneWidget);
  });
}
