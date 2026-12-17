import 'task_summary.dart';

/// Input for create_task. The database supplies the ID and initial status.
class NewTask {
  NewTask({
    required this.projectPhaseId,
    required this.activity,
    required this.scope,
    this.floorId,
    List<String> apartmentIds = const [],
    this.roomTypeId,
    this.contractorId,
    this.agreedPrice,
    this.dueDate,
  }) : apartmentIds = List.unmodifiable(apartmentIds);

  final String projectPhaseId;
  final String activity;
  final TaskScope scope;
  final String? floorId;
  final List<String> apartmentIds;
  final String? roomTypeId;
  final String? contractorId;
  final double? agreedPrice;
  final DateTime? dueDate;
}
