class Photo {
  const Photo({
    required this.id,
    this.taskId,
    this.defectId,
    this.authorId,
    required this.storagePath,
    required this.createdAt,
  });

  final String id;
  final String? taskId;
  final String? defectId;
  final String? authorId;
  final String storagePath;
  final DateTime createdAt;

  factory Photo.fromJson(Map<String, dynamic> json) => Photo(
    id: json['id'] as String,
    taskId: json['task_id'] as String?,
    defectId: json['defect_id'] as String?,
    authorId: json['author_id'] as String?,
    storagePath: json['storage_path'] as String,
    createdAt: DateTime.parse(json['created_at'] as String),
  );
}
