/// One project from project_summary, with its counters for the list (#9).
class ProjectSummary {
  ProjectSummary.fromJson(Map<String, dynamic> json, {this.imageUrl})
    : id = json['project_id'] as String,
      name = json['name'] as String,
      type = json['type'] as String,
      address = json['address'] as String?,
      totalTasks = json['total_tasks'] as int,
      completedTasks = json['completed_tasks'] as int,
      inProgressTasks = json['in_progress_tasks'] as int,
      notStartedTasks = json['not_started_tasks'] as int,
      overdueTasks = json['overdue_tasks'] as int,
      daysLate = json['days_late'] as int,
      engineerCount = json['engineer_count'] as int,
      phasesInProgress = (json['phases_in_progress'] as List).cast<String>(),
      floorCount = json['floor_count'] as int,
      apartmentCount = json['apartment_count'] as int,
      openDefects = json['open_defects'] as int;

  final String id;
  final String name;
  final String type;
  final String? address;

  /// Temporary link to the cover photo, or null if there is none.
  final String? imageUrl;

  final int totalTasks;
  final int completedTasks;
  final int inProgressTasks;
  final int notStartedTasks;
  final int overdueTasks;

  /// Days since the due date of the oldest late task.
  final int daysLate;
  final int engineerCount;
  final List<String> phasesInProgress;
  final int floorCount;
  final int apartmentCount;

  /// Defects of the project that are not resolved yet (#21).
  final int openDefects;

  /// Completed share of the tasks, from 0 to 1. A project without tasks is 0.
  double get progress => totalTasks == 0 ? 0 : completedTasks / totalTasks;

  bool get isLate => overdueTasks > 0;
}
