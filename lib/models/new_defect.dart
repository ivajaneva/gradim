import 'defect.dart';

/// A defect to report with report_defect (#25).
///
/// [id] and [photoId] are created by the app once per form, so a retry after
/// a lost response saves neither the defect nor the photo twice.
class NewDefect {
  const NewDefect({
    required this.id,
    required this.projectId,
    required this.taskId,
    required this.note,
    this.severity = DefectSeverity.medium,
    this.apartmentId,
    this.dueDate,
    required this.photoId,
  });

  final String id;
  final String projectId;
  final String taskId;
  final String note;
  final DefectSeverity severity;
  final String? apartmentId;
  final DateTime? dueDate;

  /// Id of the photo, used only when the defect has a photo.
  final String photoId;

  /// Where the photo is stored: {project_id}/defects/{photo_id}.jpg.
  String get photoPath => '$projectId/defects/$photoId.jpg';
}
