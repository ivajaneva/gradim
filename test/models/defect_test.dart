import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/models/new_defect.dart';

Map<String, dynamic> row({
  String status = 'in_repair',
  String? dueDate = '2026-12-20',
  String? photo = 'p/defects/x.jpg',
}) => {
  'defect_id': 'd',
  'code': 'GR-009',
  'project_id': 'p',
  'project_name': 'Liman 4',
  'task_id': 't',
  'task_activity': 'Tiling',
  'apartment_label': '12',
  'room_type_name': 'Bathroom',
  'contractor_name': 'Jovan',
  'contractor_phone': '064',
  'severity': 'critical',
  'status': status,
  'note': 'Leak',
  'due_date': dueDate,
  'is_overdue': true,
  'created_at': '2026-12-17T10:00:00Z',
  'photo_path': photo,
};

void main() {
  test('reads a defect_overview row', () {
    final defect = DefectSummary.fromJson(row(), imageUrl: 'signed');

    expect(defect.code, 'GR-009');
    expect(defect.status, DefectStatus.inRepair);
    expect(defect.severity, DefectSeverity.critical);
    expect(defect.dueDate, DateTime(2026, 12, 20));
    expect(defect.isOverdue, isTrue);
    expect(defect.createdAt, DateTime.utc(2026, 12, 17, 10));
    expect(defect.imageUrl, 'signed');
    expect(defect.isActive, isTrue);
  });

  test('optional values may be missing', () {
    final defect = DefectSummary.fromJson(
      row(status: 'resolved', dueDate: null, photo: null),
    );
    expect(defect.dueDate, isNull);
    expect(defect.photoPath, isNull);
    expect(defect.isActive, isFalse);
  });

  test('every database value has an enum value and back', () {
    for (final value in ['open', 'reported', 'in_repair', 'resolved']) {
      expect(DefectStatus.fromJson(value).value, value);
    }
    for (final value in ['low', 'medium', 'high', 'critical']) {
      expect(DefectSeverity.fromJson(value).value, value);
    }
    expect(() => DefectStatus.fromJson('closed'), throwsFormatException);
    expect(() => DefectSeverity.fromJson('urgent'), throwsFormatException);
  });

  test('the photo path follows the storage layout', () {
    const defect = NewDefect(
      id: 'd',
      projectId: 'p',
      taskId: 't',
      note: 'n',
      photoId: 'f',
    );
    expect(defect.photoPath, 'p/defects/f.jpg');
    expect(defect.severity, DefectSeverity.medium);
  });
}
