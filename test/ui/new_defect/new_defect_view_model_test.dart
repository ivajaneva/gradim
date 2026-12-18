import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
import 'package:gradim/ui/new_defect/new_defect_view_model.dart';

import '../../fakes/fake_building_repository.dart';
import '../../fakes/fake_defect_repository.dart';
import '../../fakes/fake_phase_repository.dart';
import '../../fakes/fake_task_repository.dart';

TaskSummary task(
  String id,
  String title, {
  String phase = 'on',
  TaskScope scope = TaskScope.apartments,
}) => TaskSummary(
  taskId: id,
  projectId: 'p',
  projectPhaseId: phase,
  phaseName: 'Finishes',
  scope: scope,
  contractorName: 'Jovan',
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
      task('t-tiles', 'Tiling'),
      task('t-roof', 'Roof', scope: TaskScope.building),
      task('t-off', 'Switched off', phase: 'off'),
    ]);
    phases = FakePhaseRepository();
    phases.projects['p'] = const Success([
      ProjectPhase(
        id: 'on',
        projectId: 'p',
        phaseId: 'c1',
        sortOrder: 1,
        isActive: true,
      ),
      ProjectPhase(
        id: 'off',
        projectId: 'p',
        phaseId: 'c2',
        sortOrder: 2,
        isActive: false,
      ),
    ]);
    building = FakeBuildingRepository();
    building.apartments['p'] = const Success([
      Apartment(id: 'a1', floorId: 'f', label: '1'),
      Apartment(id: 'a2', floorId: 'f', label: '2'),
      Apartment(id: 'a3', floorId: 'f', label: '3'),
    ]);
    defects = FakeDefectRepository();
    defects.coverage['t-tiles'] = const Success({'a2'});
    defects.coverage['t-roof'] = const Success({'a1', 'a2', 'a3'});
  });

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [
        taskRepositoryProvider.overrideWithValue(tasks),
        phaseRepositoryProvider.overrideWithValue(phases),
        buildingRepositoryProvider.overrideWithValue(building),
        defectRepositoryProvider.overrideWithValue(defects),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<NewDefectState> load(
    ProviderContainer container,
    NewDefectArgs args,
  ) async {
    final provider = newDefectViewModelProvider(args);
    container.listen(provider, (_, _) {});
    final result = await container.read(provider.future);
    return (result as Success<NewDefectState>).value;
  }

  NewDefectState read(ProviderContainer container, NewDefectArgs args) =>
      (container.read(newDefectViewModelProvider(args)).requireValue
              as Success<NewDefectState>)
          .value;

  test('offers only tasks of active phases, sorted by title', () async {
    final form = await load(container(), (projectId: 'p', taskId: null));

    expect(form.tasks.map((t) => t.taskId), ['t-roof', 't-tiles']);
    expect(form.task, isNull);
    expect(form.coverage, isNull);
    expect(form.severity, DefectSeverity.medium);
    expect(form.invalidFields, {NewDefectField.task, NewDefectField.note});
  });

  test('a task with one apartment has it selected', () async {
    final form = await load(container(), (projectId: 'p', taskId: 't-tiles'));

    expect(form.task?.taskId, 't-tiles');
    expect(form.coveredApartments.map((a) => a.id), ['a2']);
    expect(form.apartmentId, 'a2');
  });

  test('a task of a switched off phase is not preselected', () async {
    final form = await load(container(), (projectId: 'p', taskId: 't-off'));
    expect(form.task, isNull);
  });

  test(
    'changing the task loads its apartments and clears the old one',
    () async {
      final c = container();
      const args = (projectId: 'p', taskId: 't-tiles');
      await load(c, args);
      final vm = c.read(newDefectViewModelProvider(args).notifier);

      final gate = defects.coverageGate = Completer();
      vm.selectTask('t-roof');
      expect(read(c, args).coverage, isA<CoverageLoading>());
      expect(read(c, args).apartmentId, isNull);
      gate.complete();
      await pumpEventQueue();

      final form = read(c, args);
      expect(form.coveredApartments.map((a) => a.label), ['1', '2', '3']);
      // Several apartments: the user chooses, or leaves it not specified.
      expect(form.apartmentId, isNull);
      vm.selectApartment('a3');
      expect(read(c, args).apartment?.label, '3');
    },
  );

  test('a late answer for an earlier task is ignored', () async {
    final c = container();
    const args = (projectId: 'p', taskId: null);
    await load(c, args);
    final vm = c.read(newDefectViewModelProvider(args).notifier);

    final gate = defects.coverageGate = Completer();
    vm.selectTask('t-roof');
    defects.coverageGate = null;
    vm.selectTask('t-tiles');
    await pumpEventQueue();
    gate.complete();
    await pumpEventQueue();

    expect(read(c, args).task?.taskId, 't-tiles');
    expect(read(c, args).coveredApartments.map((a) => a.id), ['a2']);
  });

  test('a failed apartment load can be retried', () async {
    defects.coverage['t-roof'] = const Failed(Failure.noConnection);
    final c = container();
    const args = (projectId: 'p', taskId: 't-roof');
    expect((await load(c, args)).coverage, isA<CoverageFailed>());

    defects.coverage['t-roof'] = const Success({'a1'});
    c.read(newDefectViewModelProvider(args).notifier).retryCoverage();
    await pumpEventQueue();
    expect(read(c, args).apartmentId, 'a1');
  });

  test('submit sends the form with the same ids on every retry', () async {
    final c = container();
    const args = (projectId: 'p', taskId: 't-tiles');
    await load(c, args);
    final vm = c.read(newDefectViewModelProvider(args).notifier);
    final photo = Uint8List.fromList([1, 2, 3]);
    final due = DateTime.now().add(const Duration(days: 3));

    vm
      ..setNote('  Grout missing \u0000')
      ..setSeverity(DefectSeverity.critical)
      ..setDueDate(due)
      ..setPhoto(photo);
    defects.reportResult = const Failed(Failure.noConnection);
    expect(await vm.submit(), isA<Failed<String>>());
    expect(read(c, args).isSubmitting, isFalse);

    defects.reportResult = const Success('saved');
    expect(await vm.submit(), isA<Success<String>>());

    final (first, firstPhoto) = defects.reports.first;
    final (second, _) = defects.reports.last;
    expect(first.projectId, 'p');
    expect(first.taskId, 't-tiles');
    expect(first.apartmentId, 'a2');
    expect(first.note, 'Grout missing');
    expect(first.severity, DefectSeverity.critical);
    expect(first.dueDate, due);
    expect(firstPhoto, photo);
    expect((second.id, second.photoId), (first.id, first.photoId));
    expect(read(c, args).savedDefectId, 'saved');

    // A saved form cannot be changed or sent again.
    vm.setNote('Other');
    expect(read(c, args).note, '  Grout missing \u0000');
    expect(await vm.submit(), isA<Failed<String>>());
    expect(defects.reports, hasLength(2));
  });

  test('an edit after a failed save gets new ids', () async {
    final c = container();
    const args = (projectId: 'p', taskId: 't-tiles');
    await load(c, args);
    final vm = c.read(newDefectViewModelProvider(args).notifier);
    vm.setNote('Crack');

    defects.reportResult = const Failed(Failure.noConnection);
    await vm.submit();
    // The first save may have reached the server: an unchanged retry
    // keeps the ids, a changed form must not reuse them.
    vm.setSeverity(DefectSeverity.critical);
    defects.reportResult = const Success('saved');
    await vm.submit();

    final (first, _) = defects.reports.first;
    final (second, _) = defects.reports.last;
    expect(second.id, isNot(first.id));
    expect(second.photoId, isNot(first.photoId));
    expect(second.severity, DefectSeverity.critical);
  });

  test('apartments loaded during a failed save are kept', () async {
    final c = container();
    const args = (projectId: 'p', taskId: null);
    await load(c, args);
    final vm = c.read(newDefectViewModelProvider(args).notifier);
    vm.setNote('Crack');

    final coverage = defects.coverageGate = Completer();
    vm.selectTask('t-roof');
    final report = defects.reportGate = Completer();
    defects.reportResult = const Failed(Failure.noConnection);
    final saving = vm.submit();
    coverage.complete();
    await pumpEventQueue();
    report.complete();
    await saving;

    final form = read(c, args);
    expect(form.isSubmitting, isFalse);
    expect(form.coverage, isA<CoverageLoaded>());
    expect(form.coveredApartments, hasLength(3));
  });

  test('an invalid form is not sent', () async {
    final c = container();
    const args = (projectId: 'p', taskId: 't-tiles');
    await load(c, args);
    final vm = c.read(newDefectViewModelProvider(args).notifier);

    vm.setNote('   ');
    expect(await vm.submit(), isA<Failed<String>>());
    vm
      ..setNote('Crack')
      ..setDueDate(DateTime.now().subtract(const Duration(days: 2)));
    expect(read(c, args).invalidFields, {NewDefectField.dueDate});
    expect(await vm.submit(), isA<Failed<String>>());
    expect(defects.reports, isEmpty);
  });

  test('the form is locked while it is saved', () async {
    final c = container();
    const args = (projectId: 'p', taskId: 't-tiles');
    await load(c, args);
    final vm = c.read(newDefectViewModelProvider(args).notifier);
    vm.setNote('Crack');

    final gate = defects.reportGate = Completer();
    final saving = vm.submit();
    expect(read(c, args).isSubmitting, isTrue);
    vm.setSeverity(DefectSeverity.low);
    expect(await vm.submit(), isA<Failed<String>>());
    gate.complete();
    await saving;

    expect(defects.reports.single.$1.severity, DefectSeverity.medium);
  });

  test('a load failure is shown and can be retried', () async {
    building.apartments['p'] = const Failed(Failure.noPermission);
    final c = container();
    const args = (projectId: 'p', taskId: null);
    final provider = newDefectViewModelProvider(args);
    c.listen(provider, (_, _) {});
    expect(
      (await c.read(provider.future) as Failed<NewDefectState>).failure,
      Failure.noPermission,
    );

    building.apartments['p'] = const Success([]);
    c.read(provider.notifier).retry();
    expect(await c.read(provider.future), isA<Success<NewDefectState>>());
  });
}
