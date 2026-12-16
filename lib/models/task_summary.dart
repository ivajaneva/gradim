/// Which part of a project a task covers.
enum TaskScope { building, floor, apartments }

enum TaskStatus {
  notStarted,
  inProgress,
  completed;

  factory TaskStatus.fromJson(String value) => switch (value) {
    'not_started' => notStarted,
    'in_progress' => inProgress,
    'completed' => completed,
    _ => throw FormatException('Unknown task status: $value'),
  };
}

/// One task from task_overview, regardless of how many apartments it covers.
class TaskSummary {
  TaskSummary({
    required this.taskId,
    required this.projectId,
    required this.projectPhaseId,
    this.phaseName,
    required this.scope,
    this.floorId,
    this.floorLabel,
    this.roomTypeId,
    this.roomTypeName,
    this.contractorId,
    this.contractorName,
    this.contractorTrade,
    this.contractorPhone,
    required this.activity,
    required this.status,
    this.dueDate,
    this.agreedPrice,
    required this.title,
    required this.isOverdue,
    required List<String> apartmentLabels,
  }) : apartmentLabels = List.unmodifiable(apartmentLabels);

  TaskSummary.fromJson(Map<String, dynamic> json)
    : this(
        taskId: json['task_id'] as String,
        projectId: json['project_id'] as String,
        projectPhaseId: json['project_phase_id'] as String,
        phaseName: json['phase_name'] as String?,
        scope: TaskScope.values.byName(json['scope'] as String),
        floorId: json['floor_id'] as String?,
        floorLabel: json['floor_label'] as String?,
        roomTypeId: json['room_type_id'] as String?,
        roomTypeName: json['room_type_name'] as String?,
        contractorId: json['contractor_id'] as String?,
        contractorName: json['contractor_name'] as String?,
        contractorTrade: json['contractor_trade'] as String?,
        contractorPhone: json['contractor_phone'] as String?,
        activity: json['activity'] as String,
        status: TaskStatus.fromJson(json['status'] as String),
        dueDate: json['due_date'] == null
            ? null
            : DateTime.parse(json['due_date'] as String),
        agreedPrice: (json['agreed_price'] as num?)?.toDouble(),
        title: json['title'] as String,
        isOverdue: json['is_overdue'] as bool,
        apartmentLabels: (json['apartment_labels'] as List).cast<String>(),
      );

  final String taskId;
  final String projectId;
  final String projectPhaseId;
  final String? phaseName;
  final TaskScope scope;
  final String? floorId;
  final String? floorLabel;
  final String? roomTypeId;
  final String? roomTypeName;
  final String? contractorId;
  final String? contractorName;
  final String? contractorTrade;
  final String? contractorPhone;
  final String activity;
  final TaskStatus status;
  final DateTime? dueDate;
  final double? agreedPrice;
  final String title;
  final bool isOverdue;
  final List<String> apartmentLabels;

  bool get isCompleted => status == TaskStatus.completed;
}
