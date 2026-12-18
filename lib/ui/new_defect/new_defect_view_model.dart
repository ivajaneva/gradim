import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/apartment.dart';
import '../../models/defect.dart';
import '../../models/new_defect.dart';
import '../../models/project_phase.dart';
import '../../models/task_summary.dart';
import '../../repositories/building_repository.dart';
import '../../repositories/defect_repository.dart';
import '../../repositories/phase_repository.dart';
import '../../repositories/task_repository.dart';

// PostgreSQL text cannot contain NUL, which trim() alone leaves intact.
String cleanDefectText(String value) => value.replaceAll('\u0000', '').trim();

enum NewDefectField { task, apartment, note, dueDate }

/// Which project and task the form is opened for. A form opened from a task
/// (task details, task completion) has the task selected already.
typedef NewDefectArgs = ({String projectId, String? taskId});

/// The apartments the selected task covers: still loading, loaded or failed.
sealed class Coverage {
  const Coverage();
}

final class CoverageLoading extends Coverage {
  const CoverageLoading();
}

final class CoverageLoaded extends Coverage {
  const CoverageLoaded(this.apartments);

  /// In building order (floor, then number).
  final List<Apartment> apartments;
}

final class CoverageFailed extends Coverage {
  const CoverageFailed(this.failure);
  final Failure failure;
}

class NewDefectState {
  const NewDefectState._({
    required this.tasks,
    required this.apartments,
    required this.defectId,
    required this.photoId,
    this.taskId,
    this.coverage,
    this.apartmentId,
    this.severity = DefectSeverity.medium,
    this.note = '',
    this.dueDate,
    this.photo,
    this.isSubmitting = false,
    this.savedDefectId,
    this.failedOnce = false,
  });

  /// Tasks of the active phases, the ones that can get a defect.
  final List<TaskSummary> tasks;

  /// All apartments of the project, in building order.
  final List<Apartment> apartments;

  /// Kept for retries, so a retry after a lost response does not save the
  /// defect twice. An edit after a failed save gets new ids: the server
  /// returns a known id without comparing the values, so an old id would
  /// drop the edit (and overwrite the saved photo).
  final String defectId;
  final String photoId;

  final String? taskId;

  /// Null until a task is selected.
  final Coverage? coverage;
  final String? apartmentId;
  final DefectSeverity severity;
  final String note;
  final DateTime? dueDate;

  /// Photo prepared by PhotoPicker (JPEG, at most 1920 px), or null.
  final Uint8List? photo;
  final bool isSubmitting;
  final String? savedDefectId;

  /// A save failed; the next edit gets new ids.
  final bool failedOnce;

  bool get _locked => isSubmitting || savedDefectId != null;

  TaskSummary? get task => tasks.where((t) => t.taskId == taskId).firstOrNull;

  /// Apartments of the selected task, empty while loading or on failure.
  List<Apartment> get coveredApartments => switch (coverage) {
    CoverageLoaded(:final apartments) => apartments,
    _ => const [],
  };

  Apartment? get apartment =>
      coveredApartments.where((a) => a.id == apartmentId).firstOrNull;

  Set<NewDefectField> get invalidFields => Set.unmodifiable({
    if (task == null) NewDefectField.task,
    if (apartmentId != null && apartment == null) NewDefectField.apartment,
    if (cleanDefectText(note).isEmpty) NewDefectField.note,
    if (dueDate != null && dueDate!.isBefore(_today())) NewDefectField.dueDate,
  });

  // Nullable values use callbacks so an explicit null clears the value.
  NewDefectState _copy({
    String? Function()? taskId,
    Coverage? Function()? coverage,
    String? Function()? apartmentId,
    DefectSeverity? severity,
    String? note,
    DateTime? Function()? dueDate,
    Uint8List? Function()? photo,
    bool? isSubmitting,
    String? savedDefectId,
    bool? failedOnce,
  }) => NewDefectState._(
    tasks: tasks,
    apartments: apartments,
    defectId: defectId,
    photoId: photoId,
    failedOnce: failedOnce ?? this.failedOnce,
    taskId: taskId == null ? this.taskId : taskId(),
    coverage: coverage == null ? this.coverage : coverage(),
    apartmentId: apartmentId == null ? this.apartmentId : apartmentId(),
    severity: severity ?? this.severity,
    note: note ?? this.note,
    dueDate: dueDate == null ? this.dueDate : dueDate(),
    photo: photo == null ? this.photo : photo(),
    isSubmitting: isSubmitting ?? this.isSubmitting,
    savedDefectId: savedDefectId ?? this.savedDefectId,
  );

  /// The form for an edit: with new ids after a failed save.
  NewDefectState _forEdit() => !failedOnce
      ? this
      : NewDefectState._(
          tasks: tasks,
          apartments: apartments,
          defectId: const Uuid().v4(),
          photoId: const Uuid().v4(),
          taskId: taskId,
          coverage: coverage,
          apartmentId: apartmentId,
          severity: severity,
          note: note,
          dueDate: dueDate,
          photo: photo,
        );
}

DateTime _today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

final newDefectViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<NewDefectViewModel, Result<NewDefectState>, NewDefectArgs>(
      NewDefectViewModel.new,
    );

/// State and actions of the New defect form (screen 10).
class NewDefectViewModel extends AsyncNotifier<Result<NewDefectState>> {
  NewDefectViewModel(this._args);

  final NewDefectArgs _args;

  @override
  Future<Result<NewDefectState>> build() async {
    final tasks = ref.watch(taskRepositoryProvider);
    final phases = ref.watch(phaseRepositoryProvider);
    final building = ref.watch(buildingRepositoryProvider);
    final defects = ref.watch(defectRepositoryProvider);
    final (taskResult, phaseResult, apartmentResult) = await (
      tasks.fetchForProject(_args.projectId),
      phases.fetchForProject(_args.projectId),
      building.fetchApartments(_args.projectId),
    ).wait;
    for (final result in [taskResult, phaseResult, apartmentResult]) {
      if (result case Failed(:final failure)) return Failed(failure);
    }

    final active = {
      for (final phase in (phaseResult as Success<List<ProjectPhase>>).value)
        if (phase.isActive) phase.id,
    };
    final available =
        (taskResult as Success<List<TaskSummary>>).value
            .where((t) => active.contains(t.projectPhaseId))
            .toList()
          ..sort(
            (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
          );
    final preselected = available.any((t) => t.taskId == _args.taskId)
        ? _args.taskId
        : null;

    var form = NewDefectState._(
      tasks: List.unmodifiable(available),
      apartments: List.unmodifiable(
        (apartmentResult as Success<List<Apartment>>).value,
      ),
      defectId: const Uuid().v4(),
      photoId: const Uuid().v4(),
      taskId: preselected,
    );
    if (preselected != null) {
      final ids = await defects.fetchTaskApartmentIds(preselected);
      form = _withCoverage(form, ids);
    }
    return Success(form);
  }

  void retry() {
    if (state.isLoading) return;
    if (state.hasError || state.value is Failed<NewDefectState>) {
      ref.invalidateSelf();
    }
  }

  NewDefectState? get _editable {
    if (state.isLoading) return null;
    final result = state.value;
    if (result is! Success<NewDefectState> || result.value._locked) return null;
    return result.value;
  }

  void _edit(NewDefectState Function(NewDefectState) change) {
    final form = _editable;
    if (form != null) state = AsyncData(Success(change(form._forEdit())));
  }

  void selectTask(String taskId) {
    final form = _editable;
    if (form == null || form.taskId == taskId) return;
    if (!form.tasks.any((t) => t.taskId == taskId)) return;
    state = AsyncData(
      Success(
        form._forEdit()._copy(
          taskId: () => taskId,
          coverage: () => const CoverageLoading(),
          apartmentId: () => null,
        ),
      ),
    );
    _loadCoverage(taskId);
  }

  /// Loads the apartments of the task again after a failure.
  void retryCoverage() {
    final form = _editable;
    if (form?.taskId case final taskId? when form!.coverage is CoverageFailed) {
      state = AsyncData(
        Success(form._copy(coverage: () => const CoverageLoading())),
      );
      _loadCoverage(taskId);
    }
  }

  Future<void> _loadCoverage(String taskId) async {
    final currentRef = ref;
    final result = await ref
        .read(defectRepositoryProvider)
        .fetchTaskApartmentIds(taskId);
    if (!currentRef.mounted) return;
    final form = state.value is Success<NewDefectState>
        ? (state.value as Success<NewDefectState>).value
        : null;
    // The user picked another task in the meantime.
    if (form == null || form.taskId != taskId) return;
    state = AsyncData(Success(_withCoverage(form, result)));
  }

  /// The form with the apartments of its task. A task with one apartment
  /// gets that apartment selected.
  NewDefectState _withCoverage(NewDefectState form, Result<Set<String>> ids) {
    final coverage = switch (ids) {
      Success(value: final ids) => CoverageLoaded(
        List.unmodifiable(form.apartments.where((a) => ids.contains(a.id))),
      ),
      Failed(:final failure) => CoverageFailed(failure),
    };
    final only = coverage is CoverageLoaded && coverage.apartments.length == 1
        ? coverage.apartments.single.id
        : null;
    return form._copy(
      coverage: () => coverage,
      apartmentId: () => form.apartmentId ?? only,
    );
  }

  /// Null means the defect is not in a specific apartment (e.g. the facade).
  void selectApartment(String? id) =>
      _edit((s) => s._copy(apartmentId: () => id));
  void setSeverity(DefectSeverity severity) =>
      _edit((s) => s._copy(severity: severity));
  void setNote(String text) => _edit((s) => s._copy(note: text));
  void setDueDate(DateTime? date) => _edit((s) => s._copy(dueDate: () => date));
  void setPhoto(Uint8List? bytes) => _edit(
    (s) => s._copy(
      photo: () =>
          bytes == null ? null : Uint8List.fromList(bytes).asUnmodifiableView(),
    ),
  );

  Future<Result<String>> submit() async {
    final form = _editable;
    if (form == null || form.invalidFields.isNotEmpty) {
      return const Failed(Failure.conflict);
    }

    final defect = NewDefect(
      id: form.defectId,
      projectId: _args.projectId,
      taskId: form.taskId!,
      note: cleanDefectText(form.note),
      severity: form.severity,
      apartmentId: form.apartmentId,
      dueDate: form.dueDate,
      photoId: form.photoId,
    );
    final currentRef = ref;
    state = AsyncData(Success(form._copy(isSubmitting: true)));
    final result = await ref
        .read(defectRepositoryProvider)
        .report(defect, photo: form.photo);
    if (!currentRef.mounted) return result;
    // The current form: apartments may have loaded during the save.
    final current = switch (state.value) {
      Success(:final value) => value,
      _ => form,
    };
    state = AsyncData(
      Success(
        result is Success<String>
            ? current._copy(isSubmitting: false, savedDefectId: result.value)
            : current._copy(isSubmitting: false, failedOnce: true),
      ),
    );
    return result;
  }
}
