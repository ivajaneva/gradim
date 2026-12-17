import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/session.dart';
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
import 'package:gradim/ui/new_task/new_task_view_model.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_building_repository.dart';
import '../../fakes/fake_contractor_repository.dart';
import '../../fakes/fake_phase_repository.dart';
import '../../fakes/fake_room_type_repository.dart';
import '../../fakes/fake_task_repository.dart';

void main() {
  group('taskTitlePreview', () {
    test('building and floor titles use the location and optional room', () {
      for (final (scope, room, expected) in [
        (TaskScope.building, null, 'Entire building – Painting'),
        (TaskScope.building, 'Kitchen', 'Entire building · Kitchen – Painting'),
        (TaskScope.floor, null, '2nd floor – Painting'),
        (TaskScope.floor, 'Hallway', '2nd floor · Hallway – Painting'),
      ]) {
        expect(
          taskTitlePreview(
            scope: scope,
            activity: ' Painting ',
            floorLabel: '2nd floor',
            roomName: room,
          ),
          expected,
        );
      }
    });

    test(
      'apartment count, labels and missing location follow task_overview',
      () {
        for (final (labels, room, expected) in [
          (<String>[], 'Kitchen', 'Apartments not specified – Tiling'),
          (['09'], null, 'Apartment 09 – Tiling'),
          (['12'], 'Bathroom', 'Apartment 12 · Bathroom – Tiling'),
          (['9', '10'], null, 'Apartments 9, 10 – Tiling'),
          (['2', 'A'], 'Kitchen', 'Apartments 2, A · Kitchen – Tiling'),
          (['1', '2', '3'], null, '3 apartments – Tiling'),
          (
            ['1', '2', '3', '4'],
            'Bathroom',
            '4 apartments · Bathroom – Tiling',
          ),
        ]) {
          expect(
            taskTitlePreview(
              scope: TaskScope.apartments,
              activity: 'Tiling',
              apartmentLabels: labels,
              roomName: room,
            ),
            expected,
          );
        }
      },
    );

    test('incomplete drafts omit dangling separators', () {
      expect(
        taskTitlePreview(scope: TaskScope.floor, activity: 'Paint'),
        'Paint',
      );
      expect(
        taskTitlePreview(scope: TaskScope.building, activity: '  '),
        'Entire building',
      );
    });
  });

  final provider = newTaskViewModelProvider('a');
  late FakeAuthRepository auth;
  late FakePhaseRepository phases;
  late FakeBuildingRepository building;
  late FakeRoomTypeRepository rooms;
  late FakeContractorRepository contractors;
  late FakeTaskRepository tasks;
  late ProviderContainer container;

  setUp(() {
    auth = FakeAuthRepository(signedInAs: 'first');
    phases = FakePhaseRepository();
    phases.projects['a'] = const Success([
      ProjectPhase(
        id: 'off',
        projectId: 'a',
        phaseId: 'x',
        sortOrder: 1,
        isActive: false,
      ),
      ProjectPhase(
        id: 'phase',
        projectId: 'a',
        phaseId: 'y',
        sortOrder: 2,
        isActive: true,
      ),
    ]);
    building = FakeBuildingRepository();
    building.floors['a'] = const Success([
      BuildingFloor(id: 'f1', projectId: 'a', label: '1st floor', sortOrder: 1),
      BuildingFloor(id: 'f2', projectId: 'a', label: '2nd floor', sortOrder: 2),
    ]);
    building.apartments['a'] = const Success([
      Apartment(id: 'a9', floorId: 'f1', label: '9'),
      Apartment(id: 'a10', floorId: 'f1', label: '10'),
      Apartment(id: 'suite', floorId: 'f2', label: 'A'),
    ]);
    rooms = FakeRoomTypeRepository()
      ..result = const Success([
        RoomType(id: 'bath', name: 'Bathroom', isCommon: false),
      ]);
    contractors = FakeContractorRepository()
      ..result = const Success([Contractor(id: 'c', name: 'Chris')]);
    tasks = FakeTaskRepository();
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        phaseRepositoryProvider.overrideWith((ref) {
          ref.watch(currentUserIdProvider);
          final repo = FakePhaseRepository();
          repo.projects.addAll(phases.projects);
          return repo;
        }),
        buildingRepositoryProvider.overrideWithValue(building),
        roomTypeRepositoryProvider.overrideWithValue(rooms),
        contractorRepositoryProvider.overrideWithValue(contractors),
        taskRepositoryProvider.overrideWithValue(tasks),
      ],
    );
  });

  NewTaskState form() =>
      (container.read(provider).requireValue as Success<NewTaskState>).value;

  Future<NewTaskViewModel> load() async {
    container.listen(provider, (_, _) {});
    await container.read(provider.future);
    return container.read(provider.notifier);
  }

  void fill(NewTaskViewModel vm) {
    vm.selectPhase('phase');
    vm.setActivity(' Tiling ');
  }

  test('loads immutable project options and filters inactive phases', () async {
    await load();
    final s = form();
    expect(s.phases.single.id, 'phase');
    expect(s.floors.map((f) => f.id), ['f1', 'f2']);
    expect(s.apartments, hasLength(3));
    expect(s.roomTypes.single.id, 'bath');
    expect(s.contractors.single.id, 'c');
    expect(() => s.apartments.clear(), throwsUnsupportedError);
    expect(() => s.phases.clear(), throwsUnsupportedError);
    expect(() => s.contractors.clear(), throwsUnsupportedError);
  });

  test('a failed options request can be retried', () async {
    building.apartments['a'] = const Failed(Failure.noConnection);
    final vm = await load();
    expect(
      (container.read(provider).requireValue as Failed<NewTaskState>).failure,
      Failure.noConnection,
    );
    building.apartments['a'] = const Success([]);
    vm.retry();
    await container.read(provider.future);
    expect(form().apartments, isEmpty);
    expect(form().phases.single.id, 'phase');
  });

  test('selects across floors in repository order and clears only incompatible fields', () async {
    final vm = await load();
    final date = DateTime(2027, 2, 3);
    fill(vm);
    vm.selectContractor('c');
    vm.setPrice('12,50');
    vm.setDueDate(date);
    vm.selectRoomType('bath');
    vm.setScope(TaskScope.floor);
    vm.selectFloor('f2');
    expect(form().titlePreview, '2nd floor · Bathroom – Tiling');
    vm.setScope(TaskScope.apartments);
    expect(form().floorId, isNull);
    vm.toggleApartment('a10');
    vm.toggleApartment('a9');
    expect(form().titlePreview, 'Apartments 9, 10 · Bathroom – Tiling');
    final before = form();
    vm.toggleApartment('a9');
    vm.toggleApartment('suite');
    expect(form().titlePreview, 'Apartments 10, A · Bathroom – Tiling');
    expect(before.apartmentIds, {'a9', 'a10'});
    expect(() => before.apartmentIds.clear(), throwsUnsupportedError);
    vm.setScope(TaskScope.apartments);
    expect(form().apartmentIds, hasLength(2));
    vm.setScope(TaskScope.building);
    vm.toggleApartment('suite');
    vm.selectFloor('f1');
    expect(form().apartmentIds, isEmpty);
    expect(form().floorId, isNull);
    expect(form().titlePreview, 'Entire building · Bathroom – Tiling');
    expect(form().contractorId, 'c');
    expect(form().projectPhaseId, 'phase');
    expect(form().agreedPrice, 12.5);
    expect(form().dueDate, date);
    vm.selectRoomType(null);
    vm.setDueDate(null);
    vm.selectContractor(null);
    expect(form().titlePreview, 'Entire building – Tiling');
    expect(form().dueDate, isNull);
    expect(form().contractorId, isNull);
    expect(tasks.created, isEmpty);
  });

  test(
    'contractor creation removes NULs before trimming name and phone',
    () async {
      final vm = await load();
      await vm.createContractor(
        name: ' Keramika Pro\u0000',
        phone: '\u0000 386600\u0000000000 ',
        trade: 'Tiler',
      );
      expect(contractors.created.single, (
        'Keramika Pro',
        '386600000000',
        'Tiler',
      ));
      await vm.createContractor(name: 'A\u0000lex', phone: ' \u0000\t ');
      expect(contractors.created.last, ('Alex', null, null));
    },
  );

  test('NUL and whitespace alone cannot satisfy required fields', () async {
    final vm = await load();
    const blank = ' \u0000\t \u0000 ';
    expect(await vm.createContractor(name: blank), isA<Failed<Contractor>>());
    expect(contractors.created, isEmpty);
    vm.selectPhase('phase');
    vm.setActivity(blank);
    expect(form().invalidFields, {NewTaskField.activity});
    expect(form().titlePreview, 'Entire building');
    expect(await vm.submit(), isA<Failed<String>>());
    expect(tasks.created, isEmpty);
  });

  test('preview and submission use the same cleaned activity', () async {
    final vm = await load();
    vm.selectPhase('phase');
    vm.setActivity('\u0000 Ti\u0000ling \u0000');
    expect(form().titlePreview, 'Entire building – Tiling');
    await vm.submit();
    expect(tasks.created.single.activity, 'Tiling');
  });

  test('invalid fields block task creation', () async {
    final vm = await load();
    expect(form().invalidFields, {NewTaskField.phase, NewTaskField.activity});
    vm.selectPhase('off');
    vm.setActivity('  \n ');
    vm.setScope(TaskScope.floor);
    vm.selectFloor('unknown');
    vm.selectContractor('unknown');
    vm.selectRoomType('unknown');
    expect(form().invalidFields, {
      NewTaskField.phase,
      NewTaskField.activity,
      NewTaskField.floor,
      NewTaskField.contractor,
      NewTaskField.roomType,
    });
    expect(await vm.submit(), isA<Failed<String>>());
    fill(vm);
    vm.selectRoomType(null);
    vm.selectContractor(null);
    vm.setScope(TaskScope.apartments);
    expect(form().invalidFields, {NewTaskField.apartments});
    expect(await vm.submit(), isA<Failed<String>>());
    vm.toggleApartment('a9');
    vm.toggleApartment('unknown');
    expect(form().invalidFields, {NewTaskField.apartments});
    expect(await vm.submit(), isA<Failed<String>>());
    expect(tasks.created, isEmpty);
  });

  test(
    'price is optional, finite, non-negative and fits numeric(14,2)',
    () async {
      final vm = await load();
      fill(vm);
      for (final price in [
        '-1',
        'NaN',
        'Infinity',
        'abc',
        '0.001',
        '1000000000000',
        '1,2.3',
      ]) {
        vm.setPrice(price);
        expect(form().invalidFields, {NewTaskField.price}, reason: price);
        expect(await vm.submit(), isA<Failed<String>>());
      }
      expect(tasks.created, isEmpty);
      for (final price in ['', '  ', '0', '0.00', '1,50', '999999999999.99']) {
        vm.setPrice(price);
        expect(form().invalidFields, isEmpty, reason: price);
      }
      vm.setPrice('0');
      expect(form().agreedPrice, 0);
    },
  );

  test('quick creation validates, selects the saved contractor and preserves the draft', () async {
    final vm = await load();
    fill(vm);
    vm.setPrice('99');
    vm.selectContractor('c');
    expect(await vm.createContractor(name: ' \t '), isA<Failed<Contractor>>());
    expect(contractors.created, isEmpty);
    final result = await vm.createContractor(
      name: ' Alex ',
      phone: '0123',
      trade: 'Tiling',
    );
    expect((result as Success<Contractor>).value.id, 'new');
    expect(contractors.created, [('Alex', '0123', 'Tiling')]);
    expect(form().contractors.map((c) => c.id), ['c', 'new']);
    expect(form().contractorId, 'new');
    expect(form().priceText, '99');
    expect(form().activity, ' Tiling ');
    expect(tasks.created, isEmpty);
  });

  test(
    'contractor failure restores the form and prevents overlapping writes',
    () async {
      final vm = await load();
      fill(vm);
      vm.selectContractor('c');
      final before = form();
      contractors.createResult = const Failed(Failure.noConnection);
      final gate = contractors.createGate = Completer<void>();
      final first = vm.createContractor(name: 'Alex');
      expect(form().isCreatingContractor, isTrue);
      expect(
        await vm.createContractor(name: 'Alex'),
        isA<Failed<Contractor>>(),
      );
      expect(await vm.submit(), isA<Failed<String>>());
      expect(contractors.created, [('Alex', null, null)]);
      expect(tasks.created, isEmpty);
      gate.complete();
      expect(
        ((await first) as Failed<Contractor>).failure,
        Failure.noConnection,
      );
      expect(form(), same(before));
    },
  );

  test('submits the complete draft once, including ordered IDs and optional values', () async {
    final vm = await load();
    fill(vm);
    final date = DateTime(2027, 4, 5);
    vm.setScope(TaskScope.apartments);
    vm.toggleApartment('suite');
    vm.toggleApartment('a9');
    vm.selectRoomType('bath');
    vm.setPrice('1200.50');
    vm.setDueDate(date);
    await vm.createContractor(name: 'Alex');
    final gate = tasks.createGate = Completer<void>();
    final first = vm.submit();
    expect(form().isSubmitting, isTrue);
    expect(await vm.submit(), isA<Failed<String>>());
    expect(await vm.createContractor(name: 'Other'), isA<Failed<Contractor>>());
    gate.complete();
    expect(((await first) as Success<String>).value, 'task-1');
    expect(form().isSubmitting, isFalse);
    expect(form().createdTaskId, 'task-1');
    expect(await vm.submit(), isA<Failed<String>>());
    final task = tasks.created.single;
    expect(task.projectPhaseId, 'phase');
    expect(task.scope, TaskScope.apartments);
    expect(task.activity, 'Tiling');
    expect(task.apartmentIds, ['a9', 'suite']);
    expect(task.floorId, isNull);
    expect(task.roomTypeId, 'bath');
    expect(task.contractorId, 'new');
    expect(task.agreedPrice, 1200.5);
    expect(task.dueDate, date);
  });

  test(
    'failed task creation preserves values for retry without optional fields',
    () async {
      final vm = await load();
      fill(vm);
      vm.setScope(TaskScope.floor);
      expect(form().invalidFields, {NewTaskField.floor});
      vm.selectFloor('f1');
      final before = form();
      tasks.createResult = const Failed(Failure.noPermission);
      expect(
        ((await vm.submit()) as Failed<String>).failure,
        Failure.noPermission,
      );
      expect(form(), same(before));
      tasks.createResult = const Success('saved');
      expect(((await vm.submit()) as Success<String>).value, 'saved');
      final task = tasks.created.last;
      expect(task.floorId, 'f1');
      expect(task.apartmentIds, isEmpty);
      expect(task.dueDate, isNull);
      expect(task.roomTypeId, isNull);
      expect(task.contractorId, isNull);
      expect(task.agreedPrice, isNull);
    },
  );

  test('project drafts and options are independent', () async {
    final vm = await load();
    fill(vm);
    final other = newTaskViewModelProvider('b');
    container.listen(other, (_, _) {});
    final empty =
        (await container.read(other.future) as Success<NewTaskState>).value;
    expect(empty.phases, isEmpty);
    expect(empty.floors, isEmpty);
    expect(empty.apartments, isEmpty);
    expect(empty.activity, isEmpty);
    container.read(other.notifier).setActivity('Other');
    expect(form().activity, ' Tiling ');
  });

  for (final saveTask in [true, false]) {
    final action = saveTask ? 'task' : 'contractor';
    test('late $action result cannot overwrite a new session', () async {
      final vm = await load();
      fill(vm);
      final gate = Completer<void>();
      contractors.createGate = tasks.createGate = gate;
      final pending = saveTask
          ? vm.submit()
          : vm.createContractor(name: 'Alex');
      await auth.signIn(email: 'second', password: 'test');
      await container.pump();
      await container.read(provider.future);
      expect(form().activity, isEmpty);
      container.read(provider.notifier).setActivity('New session');
      gate.complete();
      await pending;
      expect(form().activity, 'New session');
      expect(form().contractorId, isNull);
      expect(form().contractors, hasLength(1));
      expect(form().createdTaskId, isNull);
    });

    test('disposing the provider during a $action save is safe', () async {
      final sub = container.listen(provider, (_, _) {});
      await container.read(provider.future);
      final vm = container.read(provider.notifier);
      fill(vm);
      final gate = Completer<void>();
      contractors.createGate = tasks.createGate = gate;
      final pending = saveTask
          ? vm.submit()
          : vm.createContractor(name: 'Alex');
      sub.close();
      await container.pump();
      expect(container.read(provider.exists), isFalse);
      gate.complete();
      await pending;
      expect(container.read(provider.exists), isFalse);
    });
  }
}
