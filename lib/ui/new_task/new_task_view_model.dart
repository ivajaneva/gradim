import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/apartment.dart';
import '../../models/building_floor.dart';
import '../../models/contractor.dart';
import '../../models/new_task.dart';
import '../../models/project_phase.dart';
import '../../models/room_type.dart';
import '../../models/task_summary.dart';
import '../../repositories/building_repository.dart';
import '../../repositories/contractor_repository.dart';
import '../../repositories/phase_repository.dart';
import '../../repositories/room_type_repository.dart';
import '../../repositories/task_repository.dart';

// PostgreSQL text cannot contain NUL, which trim() alone leaves intact.
String cleanTaskText(String value) => value.replaceAll('\u0000', '').trim();

enum NewTaskField {
  phase,
  activity,
  floor,
  apartments,
  roomType,
  contractor,
  price,
}

class NewTaskState {
  const NewTaskState._({
    required this.phases,
    required this.floors,
    required this.apartments,
    required this.roomTypes,
    required this.contractors,
    this.projectPhaseId,
    this.activity = '',
    this.scope = TaskScope.building,
    this.floorId,
    this.apartmentIds = const {},
    this.roomTypeId,
    this.contractorId,
    this.priceText = '',
    this.dueDate,
    this.isCreatingContractor = false,
    this.isSubmitting = false,
    this.createdTaskId,
  });

  final List<ProjectPhase> phases;
  final List<BuildingFloor> floors;
  final List<Apartment> apartments;
  final List<RoomType> roomTypes;
  final List<Contractor> contractors;

  final String? projectPhaseId;
  final String activity;
  final TaskScope scope;
  final String? floorId;
  final Set<String> apartmentIds;
  final String? roomTypeId;
  final String? contractorId;
  final String priceText;
  final DateTime? dueDate;
  final bool isCreatingContractor;
  final bool isSubmitting;
  final String? createdTaskId;

  bool get _locked =>
      isCreatingContractor || isSubmitting || createdTaskId != null;

  BuildingFloor? get _floor => floors.where((f) => f.id == floorId).firstOrNull;
  RoomType? get _room => roomTypes.where((r) => r.id == roomTypeId).firstOrNull;

  // Filter the ordered options, not the order in which chips were tapped.
  Iterable<Apartment> get _selectedApartments =>
      apartments.where((a) => apartmentIds.contains(a.id));

  String get titlePreview => taskTitlePreview(
    scope: scope,
    activity: activity,
    floorLabel: _floor?.label,
    apartmentLabels: _selectedApartments.map((a) => a.label).toList(),
    roomName: _room?.name,
  );

  // The database stores numeric(14,2). Accept either decimal separator,
  // without grouping separators or silent rounding.
  double? get agreedPrice {
    final text = priceText.trim();
    if (!RegExp(r'^\d+([.,]\d{1,2})?$').hasMatch(text)) return null;
    final value = double.tryParse(text.replaceAll(',', '.'));
    return value != null && value.isFinite && value < 1e12 ? value : null;
  }

  Set<NewTaskField> get invalidFields => Set.unmodifiable({
    if (!phases.any((p) => p.id == projectPhaseId)) NewTaskField.phase,
    if (cleanTaskText(activity).isEmpty) NewTaskField.activity,
    if (scope == TaskScope.floor && _floor == null) NewTaskField.floor,
    if (scope == TaskScope.apartments &&
        (apartmentIds.isEmpty ||
            _selectedApartments.length != apartmentIds.length))
      NewTaskField.apartments,
    if (roomTypeId != null && _room == null) NewTaskField.roomType,
    if (contractorId != null && !contractors.any((c) => c.id == contractorId))
      NewTaskField.contractor,
    if (priceText.trim().isNotEmpty && agreedPrice == null) NewTaskField.price,
  });

  // Nullable selections use callbacks so an explicit null clears the value.
  NewTaskState _copy({
    String? Function()? projectPhaseId,
    String? activity,
    TaskScope? scope,
    String? Function()? floorId,
    Set<String>? apartmentIds,
    String? Function()? roomTypeId,
    String? Function()? contractorId,
    String? priceText,
    DateTime? Function()? dueDate,
    List<Contractor>? contractors,
    bool? isCreatingContractor,
    bool? isSubmitting,
    String? createdTaskId,
  }) => NewTaskState._(
    phases: phases,
    floors: floors,
    apartments: apartments,
    roomTypes: roomTypes,
    contractors: contractors ?? this.contractors,
    projectPhaseId: projectPhaseId == null
        ? this.projectPhaseId
        : projectPhaseId(),
    activity: activity ?? this.activity,
    scope: scope ?? this.scope,
    floorId: floorId == null ? this.floorId : floorId(),
    apartmentIds: apartmentIds ?? this.apartmentIds,
    roomTypeId: roomTypeId == null ? this.roomTypeId : roomTypeId(),
    contractorId: contractorId == null ? this.contractorId : contractorId(),
    priceText: priceText ?? this.priceText,
    dueDate: dueDate == null ? this.dueDate : dueDate(),
    isCreatingContractor: isCreatingContractor ?? this.isCreatingContractor,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    createdTaskId: createdTaskId ?? this.createdTaskId,
  );
}

final newTaskViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<NewTaskViewModel, Result<NewTaskState>, String>(
      NewTaskViewModel.new,
    );

class NewTaskViewModel extends AsyncNotifier<Result<NewTaskState>> {
  NewTaskViewModel(this._projectId);

  final String _projectId;

  @override
  Future<Result<NewTaskState>> build() async {
    final phases = ref.watch(phaseRepositoryProvider);
    final building = ref.watch(buildingRepositoryProvider);
    final rooms = ref.watch(roomTypeRepositoryProvider);
    final contractors = ref.watch(contractorRepositoryProvider);
    final (
      phaseResult,
      floorResult,
      apartmentResult,
      roomResult,
      contractorResult,
    ) = await (
      phases.fetchForProject(_projectId),
      building.fetchFloors(_projectId),
      building.fetchApartments(_projectId),
      rooms.fetchAll(),
      contractors.fetchAll(),
    ).wait;

    for (final result in [
      phaseResult,
      floorResult,
      apartmentResult,
      roomResult,
      contractorResult,
    ]) {
      if (result case Failed(:final failure)) return Failed(failure);
    }
    return Success(
      NewTaskState._(
        phases: List.unmodifiable(
          (phaseResult as Success<List<ProjectPhase>>).value.where(
            (p) => p.isActive,
          ),
        ),
        floors: List.unmodifiable(
          (floorResult as Success<List<BuildingFloor>>).value,
        ),
        apartments: List.unmodifiable(
          (apartmentResult as Success<List<Apartment>>).value,
        ),
        roomTypes: List.unmodifiable(
          (roomResult as Success<List<RoomType>>).value,
        ),
        contractors: List.unmodifiable(
          (contractorResult as Success<List<Contractor>>).value,
        ),
      ),
    );
  }

  void retry() {
    if (state.isLoading) return;
    if (state.hasError || state.value is Failed<NewTaskState>) {
      ref.invalidateSelf();
    }
  }

  NewTaskState? get _editable {
    if (state.isLoading) return null;
    final result = state.value;
    if (result is! Success<NewTaskState> || result.value._locked) return null;
    return result.value;
  }

  void _edit(NewTaskState Function(NewTaskState) change) {
    final form = _editable;
    if (form != null) state = AsyncData(Success(change(form)));
  }

  void selectPhase(String? id) =>
      _edit((s) => s._copy(projectPhaseId: () => id));
  void setActivity(String text) => _edit((s) => s._copy(activity: text));
  void setScope(TaskScope scope) => _edit(
    (s) => s.scope == scope
        ? s
        : s._copy(scope: scope, floorId: () => null, apartmentIds: const {}),
  );
  void selectFloor(String? id) =>
      _edit((s) => s.scope == TaskScope.floor ? s._copy(floorId: () => id) : s);

  void toggleApartment(String id) => _edit((s) {
    if (s.scope != TaskScope.apartments) return s;
    final ids = {...s.apartmentIds};
    if (!ids.remove(id)) ids.add(id);
    return s._copy(apartmentIds: Set.unmodifiable(ids));
  });

  void selectRoomType(String? id) =>
      _edit((s) => s._copy(roomTypeId: () => id));
  void selectContractor(String? id) =>
      _edit((s) => s._copy(contractorId: () => id));
  void setPrice(String text) => _edit((s) => s._copy(priceText: text));
  void setDueDate(DateTime? date) => _edit((s) => s._copy(dueDate: () => date));

  Future<Result<Contractor>> createContractor({
    required String name,
    String? phone,
    String? trade,
  }) async {
    final form = _editable;
    final cleanName = cleanTaskText(name);
    final cleanPhone = cleanTaskText(phone ?? '');
    if (form == null || cleanName.isEmpty) {
      return const Failed(Failure.conflict);
    }

    final currentRef = ref;
    state = AsyncData(Success(form._copy(isCreatingContractor: true)));
    final result = await ref
        .read(contractorRepositoryProvider)
        .create(
          name: cleanName,
          phone: cleanPhone.isEmpty ? null : cleanPhone,
          trade: trade,
        );
    if (!currentRef.mounted) return result;
    if (result case Success(:final value)) {
      state = AsyncData(
        Success(
          form._copy(
            contractors: List.unmodifiable([...form.contractors, value]),
            contractorId: () => value.id,
          ),
        ),
      );
    } else {
      state = AsyncData(Success(form));
    }
    return result;
  }

  Future<Result<String>> submit() async {
    final form = _editable;
    if (form == null || form.invalidFields.isNotEmpty) {
      return const Failed(Failure.conflict);
    }

    final task = NewTask(
      projectPhaseId: form.projectPhaseId!,
      activity: cleanTaskText(form.activity),
      scope: form.scope,
      floorId: form.floorId,
      apartmentIds: form._selectedApartments.map((a) => a.id).toList(),
      roomTypeId: form.roomTypeId,
      contractorId: form.contractorId,
      agreedPrice: form.agreedPrice,
      dueDate: form.dueDate,
    );
    final currentRef = ref;
    state = AsyncData(Success(form._copy(isSubmitting: true)));
    final result = await ref.read(taskRepositoryProvider).create(task);
    if (!currentRef.mounted) return result;
    state = AsyncData(
      Success(
        result is Success<String>
            ? form._copy(createdTaskId: result.value)
            : form,
      ),
    );
    return result;
  }
}

/// Mirrors task_overview. Pass selected labels in BuildingRepository order.
String taskTitlePreview({
  required TaskScope scope,
  required String activity,
  String? floorLabel,
  List<String> apartmentLabels = const [],
  String? roomName,
}) {
  final location = switch (scope) {
    TaskScope.building => 'Entire building',
    TaskScope.floor => floorLabel,
    TaskScope.apartments => switch (apartmentLabels.length) {
      0 => 'Apartments not specified',
      1 => 'Apartment ${apartmentLabels.first}',
      2 => 'Apartments ${apartmentLabels.join(', ')}',
      _ => '${apartmentLabels.length} apartments',
    },
  };
  final showRoom = scope != TaskScope.apartments || apartmentLabels.isNotEmpty;
  final prefix = [?location, if (showRoom) ?roomName].join(' · ');
  final cleanActivity = cleanTaskText(activity);
  return [
    if (prefix.isNotEmpty) prefix,
    if (cleanActivity.isNotEmpty) cleanActivity,
  ].join(' – ');
}
