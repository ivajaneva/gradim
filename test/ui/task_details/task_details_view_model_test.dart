import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/photo.dart';
import 'package:gradim/models/task_detail.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/photo_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/ui/task_details/task_details_view_model.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_photo_repository.dart';
import '../../fakes/fake_task_repository.dart';

TaskDetail detail(TaskStatus status) => TaskDetail(
  summary: TaskSummary(
    taskId: 't',
    projectId: 'p',
    projectPhaseId: 'phase',
    scope: TaskScope.building,
    activity: 'Paint',
    status: status,
    title: 'Entire building – Paint',
    isOverdue: false,
    apartmentLabels: const [],
  ),
  createdAt: DateTime.utc(2026),
);

void main() {
  late FakeAuthRepository auth;
  late FakeTaskRepository tasks;
  late FakePhotoRepository photos;
  late ProviderContainer container;
  final detailsProvider = taskDetailsViewModelProvider('t');
  final bytes = Uint8List.fromList([1, 2]);
  final photo = Photo(
    id: 'a',
    taskId: 't',
    storagePath: 'p/tasks/a.jpg',
    createdAt: DateTime.utc(2026),
  );

  setUp(() {
    auth = FakeAuthRepository(signedInAs: 'first');
    tasks = FakeTaskRepository();
    tasks.details['t'] = Success(detail(TaskStatus.notStarted));
    photos = FakePhotoRepository()..uploadResult = Success(photo);
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        taskRepositoryProvider.overrideWithValue(tasks),
        photoRepositoryProvider.overrideWithValue(photos),
      ],
    );
  });

  TaskDetailsState details() =>
      (container.read(detailsProvider).requireValue
              as Success<TaskDetailsState>)
          .value;
  Future<TaskDetailsViewModel> loadDetails() async {
    container.listen(detailsProvider, (_, _) {});
    await container.read(detailsProvider.future);
    return container.read(detailsProvider.notifier);
  }

  group('TaskDetailsViewModel', () {
    test('preserves order and task data when one URL fails', () async {
      final second = Photo(
        id: 'b',
        taskId: 't',
        storagePath: 'b',
        createdAt: DateTime.utc(2025),
      );
      photos.photos['t'] = Success([photo, second]);
      photos.urls['b'] = const Failed(Failure.noPermission);
      await loadDetails();
      expect(details().detail.summary.taskId, 't');
      expect(details().photos.map((item) => item.photo), [photo, second]);
      expect(
        (details().photos.first.url as Success<String>).value,
        'signed/p/tasks/a.jpg',
      );
      expect(
        (details().photos.last.url as Failed<String>).failure,
        Failure.noPermission,
      );
    });

    test('retries missing details and photo list independently', () async {
      tasks.details.clear();
      final vm = await loadDetails();
      expect(
        container.read(detailsProvider).requireValue,
        isA<Failed<TaskDetailsState>>(),
      );
      expect(photos.requests, isEmpty);
      tasks.details['t'] = Success(detail(TaskStatus.notStarted));
      photos.photos['t'] = const Failed(Failure.noConnection);
      await vm.reload();
      expect(details().photoFailure, Failure.noConnection);
      photos.photos.clear();
      await vm.reload();
      expect(details().photoFailure, isNull);
    });

    test('start locks conflicting operations and refreshes the task', () async {
      final vm = await loadDetails();
      final gate = tasks.updateGate = Completer<void>();
      final pending = vm.startTask();
      expect(details().isStarting, isTrue);
      expect(await vm.startTask(), isA<Failed<void>>());
      expect(await vm.uploadPhoto(bytes), isA<Failed<void>>());
      await vm.reload();
      tasks.details['t'] = Success(detail(TaskStatus.inProgress));
      gate.complete();
      await pending;
      expect(tasks.updates, [('t', TaskStatus.inProgress, null)]);
      expect(tasks.detailRequests, ['t', 't']);
      expect(details().detail.summary.status, TaskStatus.inProgress);
      expect(details().isBusy, isFalse);
      expect(await vm.startTask(), isA<Failed<void>>());
    });

    test(
      'failed writes keep data, successful upload refreshes only photos',
      () async {
        final vm = await loadDetails();
        tasks.updateResult = const Failed(Failure.noPermission);
        await vm.startTask();
        expect(details().operationFailure, Failure.noPermission);
        photos.uploadResult = const Failed(Failure.noConnection);
        await vm.uploadPhoto(bytes);
        expect(details().operationFailure, Failure.noConnection);
        photos.uploadResult = Success(photo);
        photos.photos['t'] = Success([photo]);
        final pending = vm.uploadPhoto(bytes);
        expect(details().isUploading, isTrue);
        expect(await vm.uploadPhoto(bytes), isA<Failed<void>>());
        await pending;
        expect(details().photos.single.photo, photo);
        expect(details().operationFailure, isNull);
        expect(photos.requests, ['t', 't']);
        expect(tasks.detailRequests, ['t']);
      },
    );

    test('late upload cannot refresh a different session', () async {
      final vm = await loadDetails();
      final gate = photos.uploadGate = Completer<void>();
      final pending = vm.uploadPhoto(bytes);
      await auth.signIn(email: 'new', password: 'test');
      await container.pump();
      await container.read(detailsProvider.future);
      gate.complete();
      expect(await pending, isA<Failed<void>>());
      expect(photos.requests, ['t', 't']);
      expect(details().isBusy, isFalse);
    });

    test('late URL results cannot replace a new session', () async {
      photos.photos['t'] = Success([photo]);
      final gate = photos.urlGate = Completer<void>();
      container.listen(detailsProvider, (_, _) {});
      await container.pump();
      expect(photos.requests, ['t']);
      photos.photos.clear();
      await auth.signIn(email: 'new', password: 'test');
      await container.pump();
      await container.read(detailsProvider.future);
      gate.complete();
      await container.pump();
      expect(details().photos, isEmpty);
    });
  });
}
