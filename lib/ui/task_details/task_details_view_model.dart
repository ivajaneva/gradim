import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/photo.dart';
import '../../models/task_detail.dart';
import '../../models/task_summary.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/photo_repository.dart';
import '../../repositories/task_repository.dart';

typedef TaskPhoto = ({Photo photo, Result<String> url});

class TaskDetailsState {
  TaskDetailsState(
    this.detail, {
    List<TaskPhoto> photos = const [],
    this.photoFailure,
    this.isStarting = false,
    this.isUploading = false,
    this.operationFailure,
  }) : photos = List.unmodifiable(photos);

  final TaskDetail detail;
  final List<TaskPhoto> photos;
  final Failure? photoFailure;
  final bool isStarting;
  final bool isUploading;
  final Failure? operationFailure;

  bool get isBusy => isStarting || isUploading;
}

final taskDetailsViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<TaskDetailsViewModel, Result<TaskDetailsState>, String>(
      TaskDetailsViewModel.new,
    );

class TaskDetailsViewModel extends AsyncNotifier<Result<TaskDetailsState>> {
  TaskDetailsViewModel(this._taskId);
  final String _taskId;

  @override
  Future<Result<TaskDetailsState>> build() async {
    final user = ref.watch(currentUserIdProvider).value;
    if (user == null) return const Failed(Failure.notAuthenticated);
    final tasks = ref.watch(taskRepositoryProvider);
    final photos = ref.watch(photoRepositoryProvider);
    final current = ref;
    final result = await tasks.fetchDetail(_taskId);
    if (!current.mounted) return const Failed(Failure.notAuthenticated);
    if (result case Failed(:final failure)) return Failed(failure);
    return Success(
      await _loadPhotos(
        current,
        photos,
        TaskDetailsState((result as Success<TaskDetail>).value),
      ),
    );
  }

  Future<TaskDetailsState> _loadPhotos(
    Ref current,
    PhotoRepository repo,
    TaskDetailsState previous,
  ) async {
    final result = await repo.fetchForTask(_taskId);
    if (!current.mounted) return previous;
    if (result case Failed(:final failure)) {
      return TaskDetailsState(
        previous.detail,
        photos: previous.photos,
        photoFailure: failure,
      );
    }
    final photos = await Future.wait(
      (result as Success<List<Photo>>).value.map(
        (photo) async =>
            (photo: photo, url: await repo.createSignedUrl(photo.storagePath)),
      ),
    );
    return TaskDetailsState(previous.detail, photos: photos);
  }

  TaskDetailsState? get _data => switch (state.value) {
    Success(:final value) when !state.isLoading => value,
    _ => null,
  };

  Future<void> reload() async {
    if (state.isLoading || _data?.isBusy == true) return;
    ref.invalidateSelf();
    await future;
  }

  Future<Result<void>> startTask() => _run();
  Future<Result<void>> uploadPhoto(Uint8List bytes) => _run(bytes: bytes);

  Future<Result<void>> _run({Uint8List? bytes}) async {
    final data = _data;
    if (data == null || data.isBusy) return const Failed(Failure.conflict);
    final starting = bytes == null;
    if (starting && data.detail.summary.status != TaskStatus.notStarted) {
      return const Failed(Failure.conflict);
    }
    final current = ref;
    final user = current.read(currentUserIdProvider).value;
    final auth = current.read(authRepositoryProvider);
    bool valid() =>
        current.mounted && user != null && auth.currentUserId == user;
    if (!valid()) return const Failed(Failure.notAuthenticated);
    TaskDetailsState withOperation({bool busy = false, Failure? failure}) =>
        TaskDetailsState(
          data.detail,
          photos: data.photos,
          photoFailure: data.photoFailure,
          isStarting: busy && starting,
          isUploading: busy && !starting,
          operationFailure: failure,
        );
    state = AsyncData(Success(withOperation(busy: true)));
    final tasks = current.read(taskRepositoryProvider);
    final photos = current.read(photoRepositoryProvider);
    final Result<void> write = starting
        ? await tasks.updateStatus(_taskId, TaskStatus.inProgress)
        : await photos.uploadTaskPhoto(
            data.detail.summary.projectId,
            _taskId,
            bytes,
          );
    if (!valid()) return const Failed(Failure.notAuthenticated);
    if (write case Failed(:final failure)) {
      state = AsyncData(Success(withOperation(failure: failure)));
      return Failed(failure);
    }
    if (starting) {
      final result = await tasks.fetchDetail(_taskId);
      if (!valid()) return const Failed(Failure.notAuthenticated);
      // The write succeeded. Retry the read rather than submitting again.
      state = AsyncData(switch (result) {
        Failed(:final failure) => Failed(failure),
        Success(:final value) => Success(
          TaskDetailsState(
            value,
            photos: data.photos,
            photoFailure: data.photoFailure,
          ),
        ),
      });
    } else {
      final refreshed = await _loadPhotos(current, photos, data);
      if (!valid()) return const Failed(Failure.notAuthenticated);
      state = AsyncData(Success(refreshed));
    }
    return const Success(null);
  }
}
