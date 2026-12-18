import 'task_summary.dart';

class TaskDetail {
  const TaskDetail({
    required this.summary,
    required this.createdAt,
    this.completedAt,
    this.completionNote,
  });

  final TaskSummary summary;
  final DateTime createdAt;
  final DateTime? completedAt;
  final String? completionNote;

  factory TaskDetail.fromJson(Map<String, dynamic> json) => TaskDetail(
    summary: TaskSummary.fromJson(json),
    createdAt: DateTime.parse(json['created_at'] as String),
    completedAt: json['completed_at'] == null
        ? null
        : DateTime.parse(json['completed_at'] as String),
    completionNote: json['completion_note'] as String?,
  );
}
