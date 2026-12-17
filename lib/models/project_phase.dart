/// A phase on a project, with its name from the phase catalogue.
class ProjectPhase {
  const ProjectPhase({
    required this.id,
    required this.projectId,
    required this.phaseId,
    this.name,
    required this.sortOrder,
    required this.isActive,
  });

  ProjectPhase.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      projectId = json['project_id'] as String,
      phaseId = json['phase_id'] as String,
      name = (json['phase'] as Map<String, dynamic>?)?['name'] as String?,
      sortOrder = json['sort_order'] as int,
      isActive = json['is_active'] as bool;

  final String id;
  final String projectId;
  final String phaseId;

  /// Null when the catalogue entry is hidden by the phase read policy.
  final String? name;
  final int sortOrder;
  final bool isActive;
}
