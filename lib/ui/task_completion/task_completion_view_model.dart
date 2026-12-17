import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/photo.dart';
import '../../models/task_detail.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/photo_repository.dart';
import '../../repositories/task_repository.dart';

class TaskCompletionState {
  const TaskCompletionState(
    this.detail, {
    this.note = '',
    this.selectedPhoto,
    this.savedPhoto,
    this.isSubmitting = false,
    this.isCompleted = false,
    this.failure,
  });

  final TaskDetail detail;
  final String note;
  final Uint8List? selectedPhoto;
  final Photo? savedPhoto;
  final bool isSubmitting;
  final bool isCompleted;
  final Failure? failure;

  TaskCompletionState _draft({
    String? note,
    Uint8List? bytes,
    bool remove = false,
    Photo? saved,
    bool submitting = false,
    bool completed = false,
    Failure? failure,
  }) => TaskCompletionState(
    detail,
    note: note ?? this.note,
    selectedPhoto: remove || saved != null ? null : bytes ?? selectedPhoto,
    savedPhoto: saved ?? savedPhoto,
    isSubmitting: submitting,
    isCompleted: completed,
    failure: failure,
  );
}

final taskCompletionViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<TaskCompletionViewModel, Result<TaskCompletionState>, String>(
      TaskCompletionViewModel.new,
    );

class TaskCompletionViewModel
    extends AsyncNotifier<Result<TaskCompletionState>> {
  TaskCompletionViewModel(this._taskId);
  final String _taskId;

  @override
  Future<Result<TaskCompletionState>> build() async {
    if (ref.watch(currentUserIdProvider).value == null) {
      return const Failed(Failure.notAuthenticated);
    }
    final result = await ref.watch(taskRepositoryProvider).fetchDetail(_taskId);
    return switch (result) {
      Failed(:final failure) => Failed(failure),
      Success(:final value) => Success(
        TaskCompletionState(value, isCompleted: value.summary.isCompleted),
      ),
    };
  }

  TaskCompletionState? get _editable => switch (state.value) {
    Success(:final value)
        when !state.isLoading && !value.isSubmitting && !value.isCompleted =>
      value,
    _ => null,
  };

  void setNote(String note) {
    final data = _editable;
    if (data != null) state = AsyncData(Success(data._draft(note: note)));
  }

  void selectPhoto(Uint8List bytes) {
    final data = _editable;
    if (data == null || data.savedPhoto != null) return;
    state = AsyncData(
      Success(
        data._draft(bytes: Uint8List.fromList(bytes).asUnmodifiableView()),
      ),
    );
  }

  void removeSelectedPhoto() {
    final data = _editable;
    if (data == null || data.savedPhoto != null) return;
    state = AsyncData(Success(data._draft(remove: true)));
  }

  Future<Result<void>> complete() async {
    final data = _editable;
    if (data == null) return const Failed(Failure.conflict);
    final current = ref;
    final user = current.read(currentUserIdProvider).value;
    final auth = current.read(authRepositoryProvider);
    // The auth client can change before Riverpod receives the session event.
    bool valid() =>
        current.mounted && user != null && auth.currentUserId == user;
    if (!valid()) return const Failed(Failure.notAuthenticated);
    final tasks = current.read(taskRepositoryProvider);
    var draft = data;
    state = AsyncData(Success(draft._draft(submitting: true)));
    if (data.selectedPhoto case final bytes?) {
      final result = await current
          .read(photoRepositoryProvider)
          .uploadTaskPhoto(data.detail.summary.projectId, _taskId, bytes);
      if (!valid()) return const Failed(Failure.notAuthenticated);
      if (result case Failed(:final failure)) {
        state = AsyncData(Success(draft._draft(failure: failure)));
        return Failed(failure);
      }
      // A retry only needs the task update once the photo is registered.
      draft = draft._draft(saved: (result as Success<Photo>).value);
      state = AsyncData(Success(draft._draft(submitting: true)));
    }
    if (!valid()) return const Failed(Failure.notAuthenticated);
    final note = draft.note.trim();
    final result = await tasks.complete(
      _taskId,
      note: note.isEmpty ? null : note,
    );
    if (!valid()) return const Failed(Failure.notAuthenticated);
    state = AsyncData(
      Success(switch (result) {
        Failed(:final failure) => draft._draft(failure: failure),
        Success() => draft._draft(completed: true),
      }),
    );
    return result;
  }
}
