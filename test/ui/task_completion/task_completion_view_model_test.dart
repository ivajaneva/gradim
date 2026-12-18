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
import 'package:gradim/ui/task_completion/task_completion_view_model.dart';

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
  final completionProvider = taskCompletionViewModelProvider('t');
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

  TaskCompletionState draft() =>
      (container.read(completionProvider).requireValue
              as Success<TaskCompletionState>)
          .value;

  Future<TaskCompletionViewModel> loadCompletion() async {
    container.listen(completionProvider, (_, _) {});
    await container.read(completionProvider.future);
    return container.read(completionProvider.notifier);
  }

  test('editing is local, immutable and removable before submission', () async {
    final vm = await loadCompletion();
    final input = Uint8List.fromList([3]);
    vm.selectPhoto(input);
    input[0] = 4;
    expect(draft().selectedPhoto, [3]);
    expect(() => draft().selectedPhoto![0] = 5, throwsUnsupportedError);
    vm.removeSelectedPhoto();
    vm.setNote('  ');
    expect(draft().selectedPhoto, isNull);
    expect(photos.uploads, isEmpty);
    expect(await vm.complete(), isA<Success<void>>());
    expect(tasks.updates, [('t', TaskStatus.completed, null)]);
    expect(draft().isCompleted, isTrue);
    expect(await vm.complete(), isA<Failed<void>>());
    expect(tasks.updates, hasLength(1));
  });

  test('upload failure retains the draft and prevents completion', () async {
    final vm = await loadCompletion();
    vm.setNote(' Ready ');
    vm.selectPhoto(bytes);
    photos.uploadResult = const Failed(Failure.noConnection);
    await vm.complete();
    expect(draft().selectedPhoto, bytes);
    expect(draft().note, ' Ready ');
    expect(draft().failure, Failure.noConnection);
    expect(tasks.updates, isEmpty);
    photos.uploadResult = Success(photo);
    await vm.complete();
    expect(photos.uploads, hasLength(2));
    expect(photos.uploads.first.$1, 'p');
    expect(photos.uploads.first.$2, 't');
    expect(tasks.updates, [('t', TaskStatus.completed, 'Ready')]);
    expect(draft().isCompleted, isTrue);
  });

  test('retry after failed completion reuses the saved photo', () async {
    final vm = await loadCompletion();
    vm.setNote('Checked');
    vm.selectPhoto(bytes);
    tasks.updateResult = const Failed(Failure.noPermission);
    await vm.complete();
    expect(draft().savedPhoto, photo);
    expect(draft().selectedPhoto, isNull);
    expect(draft().note, 'Checked');
    expect(draft().failure, Failure.noPermission);
    vm.removeSelectedPhoto();
    vm.selectPhoto(bytes);
    vm.setNote('Rechecked');
    tasks.updateResult = const Success(null);
    await vm.complete();
    expect(photos.uploads, hasLength(1));
    expect(tasks.updates.last, ('t', TaskStatus.completed, 'Rechecked'));
    expect(draft().isCompleted, isTrue);
    expect(draft().failure, isNull);
  });

  test('rejects duplicate submissions and edits during both writes', () async {
    final vm = await loadCompletion();
    vm.selectPhoto(bytes);
    final upload = photos.uploadGate = Completer<void>();
    final update = tasks.updateGate = Completer<void>();
    final pending = vm.complete();
    expect(draft().isSubmitting, isTrue);
    expect(await vm.complete(), isA<Failed<void>>());
    vm.removeSelectedPhoto();
    vm.setNote('ignored');
    expect(draft().selectedPhoto, bytes);
    expect(tasks.updates, isEmpty);
    upload.complete();
    await container.pump();
    expect(draft().savedPhoto, photo);
    expect(await vm.complete(), isA<Failed<void>>());
    update.complete();
    await pending;
    expect(photos.uploads, hasLength(1));
    expect(tasks.updates, [('t', TaskStatus.completed, null)]);
  });

  for (final uploading in [true, false]) {
    test(
      'changed session discards pending ${uploading ? "upload" : "completion"}',
      () async {
        final vm = await loadCompletion();
        final gate = Completer<void>();
        if (uploading) {
          vm.selectPhoto(bytes);
          photos.uploadGate = gate;
        } else {
          tasks.updateGate = gate;
        }
        final pending = vm.complete();
        await auth.signIn(email: 'new', password: 'test');
        await container.pump();
        await container.read(completionProvider.future);
        vm.setNote('New draft');
        gate.complete();
        expect(await pending, isA<Failed<void>>());
        expect(tasks.updates, hasLength(uploading ? 0 : 1));
        expect(draft().note, 'New draft');
        expect(draft().savedPhoto, isNull);
        expect(draft().isCompleted, isFalse);
      },
    );
  }
  test('sign-out before the auth event prevents the second write', () async {
    final vm = await loadCompletion();
    vm.selectPhoto(bytes);
    final gate = photos.uploadGate = Completer<void>();
    final pending = vm.complete();
    gate.complete();
    await auth.signOut();
    await pending;
    expect(tasks.updates, isEmpty);
  });

  test('a stale detail read cannot replace the next user’s draft', () async {
    final gate = tasks.detailGate = Completer<void>();
    tasks.details['t'] = Success(detail(TaskStatus.completed));
    container.listen(completionProvider, (_, _) {});
    await container.pump();
    expect(tasks.detailRequests, ['t']);
    tasks.detailGate = null;
    tasks.details['t'] = Success(detail(TaskStatus.inProgress));
    await auth.signIn(email: 'new', password: 'test');
    await container.pump();
    await container.read(completionProvider.future);
    container.read(completionProvider.notifier).setNote('New draft');
    gate.complete();
    await container.pump();
    expect(draft().note, 'New draft');
    expect(draft().isCompleted, isFalse);
  });

  test('already completed tasks cannot be submitted again', () async {
    tasks.details['t'] = Success(detail(TaskStatus.completed));
    final vm = await loadCompletion();
    expect(await vm.complete(), isA<Failed<void>>());
    expect(tasks.updates, isEmpty);
  });
}
