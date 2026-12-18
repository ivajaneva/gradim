import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../../repositories/defect_repository.dart';
import '../defects/defects_view_model.dart';
import '../defects/task_defects_view_model.dart';
import '../project_overview/project_overview_view_model.dart';
import '../projects/projects_view_model.dart';

/// The next step of a defect: open → reported → in repair → resolved.
/// Null for a resolved defect.
DefectStatus? nextStatus(DefectStatus status) => switch (status) {
  DefectStatus.open => DefectStatus.reported,
  DefectStatus.reported => DefectStatus.inRepair,
  DefectStatus.inRepair => DefectStatus.resolved,
  DefectStatus.resolved => null,
};

class DefectDetailsState {
  const DefectDetailsState(this.detail, {this.isSaving = false, this.failure});

  final DefectDetail detail;

  /// A status change, note or photo is being saved.
  final bool isSaving;

  /// Why the last change was not saved, or null.
  final Failure? failure;
}

final defectDetailsViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<DefectDetailsViewModel, Result<DefectDetailsState>, String>(
      DefectDetailsViewModel.new,
    );

/// State and actions of the defect details (screen 13).
class DefectDetailsViewModel extends AsyncNotifier<Result<DefectDetailsState>> {
  DefectDetailsViewModel(this._defectId);

  final String _defectId;

  /// The last entry that failed, with its id. A retry of the same note or
  /// photo reuses the id, so it is not saved twice after a lost response;
  /// anything else gets a new id.
  ({String id, String? note, Uint8List? photo})? _failedEntry;

  String _entryId(String? note, Uint8List? photo) {
    final failed = _failedEntry;
    if (failed != null &&
        failed.note == note &&
        (failed.photo == null) == (photo == null) &&
        (photo == null || listEquals(failed.photo, photo))) {
      return failed.id;
    }
    return const Uuid().v4();
  }

  @override
  Future<Result<DefectDetailsState>> build() async {
    final result = await ref
        .watch(defectRepositoryProvider)
        .fetchDetail(_defectId);
    return switch (result) {
      Success(:final value) => Success(DefectDetailsState(value)),
      Failed(:final failure) => Failed(failure),
    };
  }

  DefectDetailsState? get _data => switch (state.value) {
    Success(:final value) when !state.isLoading && !value.isSaving => value,
    _ => null,
  };

  Future<void> reload() async {
    if (state.isLoading) return;
    ref.invalidateSelf();
    await future;
  }

  /// Moves the defect to its next status.
  Future<Result<void>> advance({String? note}) async {
    final data = _data;
    final to = data == null ? null : nextStatus(data.detail.summary.status);
    if (data == null || to == null) return const Failed(Failure.conflict);
    return _save(
      data,
      (repository) => repository.changeStatus(
        _defectId,
        from: data.detail.summary.status,
        to: to,
        note: note,
      ),
    );
  }

  Future<Result<void>> addNote(String note) async {
    final text = note.trim();
    if (text.isEmpty) return const Failed(Failure.conflict);
    return _addEntry(note: text);
  }

  Future<Result<void>> addPhoto(Uint8List photo) => _addEntry(photo: photo);

  Future<Result<void>> _addEntry({String? note, Uint8List? photo}) async {
    final data = _data;
    if (data == null) return const Failed(Failure.conflict);
    final id = _entryId(note, photo);
    final result = await _save(
      data,
      (repository) => repository.addEntry(
        data.detail.summary.projectId,
        _defectId,
        note: note,
        photo: photo,
        entryId: id,
      ),
    );
    _failedEntry = result is Failed<void>
        ? (id: id, note: note, photo: photo)
        : null;
    return result;
  }

  Future<Result<void>> _save(
    DefectDetailsState data,
    Future<Result<void>> Function(DefectRepository repository) write,
  ) async {
    final currentRef = ref;
    final repository = ref.read(defectRepositoryProvider);
    state = AsyncData(Success(DefectDetailsState(data.detail, isSaving: true)));
    final result = await write(repository);
    if (!currentRef.mounted) return result;

    final failure = result is Failed<void> ? result.failure : null;
    // After a change, or when someone else changed the defect, show the
    // defect as it is now.
    if (failure == null || failure == Failure.conflict) {
      final fresh = await repository.fetchDetail(_defectId);
      if (!currentRef.mounted) return result;
      state = AsyncData(
        Success(
          DefectDetailsState(
            fresh is Success<DefectDetail> ? fresh.value : data.detail,
            failure: failure,
          ),
        ),
      );
      if (failure == null) {
        ref.invalidate(defectsViewModelProvider);
        ref.invalidate(taskDefectsViewModelProvider);
        // A resolved defect is no longer counted as open.
        ref.invalidate(projectOverviewViewModelProvider);
        ref.invalidate(projectsViewModelProvider);
      }
    } else {
      state = AsyncData(
        Success(DefectDetailsState(data.detail, failure: failure)),
      );
    }
    return result;
  }
}
