/// How serious a defect is.
enum DefectSeverity {
  low('low'),
  medium('medium'),
  high('high'),
  critical('critical');

  const DefectSeverity(this.value);

  /// The value in the database.
  final String value;

  factory DefectSeverity.fromJson(String value) => values.firstWhere(
    (severity) => severity.value == value,
    orElse: () => throw FormatException('Unknown defect severity: $value'),
  );
}

/// Where a defect is in its repair.
enum DefectStatus {
  open('open'),
  reported('reported'),
  inRepair('in_repair'),
  resolved('resolved');

  const DefectStatus(this.value);

  /// The value in the database.
  final String value;

  factory DefectStatus.fromJson(String value) => values.firstWhere(
    (status) => status.value == value,
    orElse: () => throw FormatException('Unknown defect status: $value'),
  );
}

/// One defect from defect_overview, for the defect list (#25).
class DefectSummary {
  DefectSummary({
    required this.id,
    required this.code,
    required this.projectId,
    required this.projectName,
    required this.taskId,
    required this.taskActivity,
    this.apartmentLabel,
    this.roomTypeName,
    this.contractorName,
    this.contractorPhone,
    this.contractorTrade,
    required this.severity,
    required this.status,
    this.note,
    this.dueDate,
    required this.isOverdue,
    required this.createdAt,
    this.photoPath,
    this.imageUrl,
  });

  DefectSummary.fromJson(Map<String, dynamic> json, {String? imageUrl})
    : this(
        id: json['defect_id'] as String,
        code: json['code'] as String,
        projectId: json['project_id'] as String,
        projectName: json['project_name'] as String,
        taskId: json['task_id'] as String,
        taskActivity: json['task_activity'] as String,
        apartmentLabel: json['apartment_label'] as String?,
        roomTypeName: json['room_type_name'] as String?,
        contractorName: json['contractor_name'] as String?,
        contractorPhone: json['contractor_phone'] as String?,
        contractorTrade: json['contractor_trade'] as String?,
        severity: DefectSeverity.fromJson(json['severity'] as String),
        status: DefectStatus.fromJson(json['status'] as String),
        note: json['note'] as String?,
        dueDate: json['due_date'] == null
            ? null
            : DateTime.parse(json['due_date'] as String),
        isOverdue: json['is_overdue'] as bool,
        createdAt: DateTime.parse(json['created_at'] as String),
        photoPath: json['photo_path'] as String?,
        imageUrl: imageUrl,
      );

  final String id;

  /// E.g. "GR-012", set by the database.
  final String code;
  final String projectId;
  final String projectName;
  final String taskId;
  final String taskActivity;
  final String? apartmentLabel;
  final String? roomTypeName;
  final String? contractorName;
  final String? contractorPhone;
  final String? contractorTrade;
  final DefectSeverity severity;
  final DefectStatus status;
  final String? note;

  /// Repair deadline.
  final DateTime? dueDate;

  /// The due date has passed and the defect is not resolved.
  final bool isOverdue;
  final DateTime createdAt;

  /// Storage path of the first photo, or null.
  final String? photoPath;

  /// Temporary link to the first photo, or null.
  final String? imageUrl;

  bool get isActive => status != DefectStatus.resolved;
}

/// One entry of the defect history (defect_event): a status change, a note
/// or a photo.
class DefectEvent {
  const DefectEvent({
    required this.id,
    this.newStatus,
    this.entry,
    this.authorName,
    required this.createdAt,
  });

  DefectEvent.fromJson(Map<String, dynamic> json)
    : this(
        id: json['id'] as String,
        newStatus: json['new_status'] == null
            ? null
            : DefectStatus.fromJson(json['new_status'] as String),
        entry: json['entry'] as String?,
        authorName:
            (json['author'] as Map<String, dynamic>?)?['full_name'] as String?,
        createdAt: DateTime.parse(json['created_at'] as String),
      );

  final String id;

  /// The status the defect moved to, or null for a note or a photo.
  final DefectStatus? newStatus;
  final String? entry;

  /// Null for older entries and for authors the user cannot see.
  final String? authorName;
  final DateTime createdAt;
}

/// Everything screen 13 shows about one defect.
class DefectDetail {
  DefectDetail({
    required this.summary,
    required List<String> photoUrls,
    required List<DefectEvent> events,
  }) : photoUrls = List.unmodifiable(photoUrls),
       events = List.unmodifiable(events);

  final DefectSummary summary;

  /// Temporary links to all photos, oldest first. A photo whose link could
  /// not be created is left out.
  final List<String> photoUrls;

  /// History, oldest first.
  final List<DefectEvent> events;
}
