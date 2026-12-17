class BuildingFloor {
  const BuildingFloor({
    required this.id,
    required this.projectId,
    required this.label,
    required this.sortOrder,
  });

  BuildingFloor.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      projectId = json['project_id'] as String,
      label = json['label'] as String,
      sortOrder = json['sort_order'] as int;

  final String id;
  final String projectId;
  final String label;
  final int sortOrder;
}
