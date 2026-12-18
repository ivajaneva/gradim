import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/task_detail.dart';

void main() {
  test('completed legacy tasks can have an unknown time and note', () {
    final task = TaskDetail.fromJson({
      'task_id': 't',
      'project_id': 'p',
      'project_phase_id': 'pp',
      'scope': 'building',
      'activity': 'Paint',
      'title': 'Entire building – Paint',
      'status': 'completed',
      'is_overdue': false,
      'apartment_labels': [],
      'created_at': '2026-03-01T10:00:00+01:00',
      'completed_at': null,
      'completion_note': null,
    });
    expect(task.createdAt, DateTime.utc(2026, 3, 1, 9));
    expect(task.summary.isCompleted, isTrue);
    expect(task.completedAt, isNull);
    expect(task.completionNote, isNull);
  });
}
