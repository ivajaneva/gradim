import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/task_summary.dart';

void main() {
  const row = {
    'task_id': 'task-1',
    'project_id': 'project-1',
    'project_phase_id': 'project-phase-1',
    'phase_name': 'Painting',
    'scope': 'floor',
    'floor_id': 'floor-2',
    'floor_label': '2nd floor',
    'room_type_id': 'room-1',
    'room_type_name': 'Hallway',
    'contractor_id': 'contractor-1',
    'contractor_name': 'Ana',
    'contractor_trade': 'Painter',
    'contractor_phone': '+381 60 000 0117',
    'activity': 'Painting',
    'status': 'in_progress',
    'due_date': '2026-12-15',
    'agreed_price': 150.25,
    'title': '2nd floor · Hallway – Painting',
    'is_overdue': true,
    'apartment_labels': <dynamic>[],
  };

  test('maps the complete floor task and preserves the database title and deadline', () {
    final task = TaskSummary.fromJson(row);

    expect(task.taskId, 'task-1');
    expect(task.projectId, 'project-1');
    expect(task.projectPhaseId, 'project-phase-1');
    expect(task.phaseName, 'Painting');
    expect(task.scope, TaskScope.floor);
    expect(task.floorId, 'floor-2');
    expect(task.floorLabel, '2nd floor');
    expect(task.roomTypeId, 'room-1');
    expect(task.roomTypeName, 'Hallway');
    expect(task.contractorId, 'contractor-1');
    expect(task.contractorName, 'Ana');
    expect(task.contractorTrade, 'Painter');
    expect(task.contractorPhone, '+381 60 000 0117');
    expect(task.activity, 'Painting');
    expect(task.status, TaskStatus.inProgress);
    expect(task.isCompleted, isFalse);
    expect(task.dueDate, DateTime(2026, 12, 15));
    expect(task.agreedPrice, 150.25);
    expect(task.title, '2nd floor · Hallway – Painting');
    expect(task.isOverdue, isTrue);
    expect(task.apartmentLabels, isEmpty);
  });

  test('accepts a building task with all optional fields null', () {
    final task = TaskSummary.fromJson({
      'task_id': 'task-2',
      'project_id': 'project-1',
      'project_phase_id': 'project-phase-1',
      'phase_name': null,
      'scope': 'building',
      'floor_id': null,
      'floor_label': null,
      'room_type_id': null,
      'room_type_name': null,
      'contractor_id': null,
      'contractor_name': null,
      'contractor_trade': null,
      'contractor_phone': null,
      'activity': 'Painting',
      'status': 'not_started',
      'due_date': null,
      'agreed_price': null,
      'title': 'Entire building – Painting',
      'is_overdue': false,
      'apartment_labels': [],
    });

    expect(task.scope, TaskScope.building);
    expect(task.status, TaskStatus.notStarted);
    expect(task.isCompleted, isFalse);
    expect(task.phaseName, isNull);
    expect(task.floorId, isNull);
    expect(task.floorLabel, isNull);
    expect(task.roomTypeId, isNull);
    expect(task.roomTypeName, isNull);
    expect(task.contractorId, isNull);
    expect(task.contractorName, isNull);
    expect(task.contractorTrade, isNull);
    expect(task.contractorPhone, isNull);
    expect(task.dueDate, isNull);
    expect(task.agreedPrice, isNull);
    expect(task.isOverdue, isFalse);
  });

  test('maps completed status and integer prices', () {
    final task = TaskSummary.fromJson({
      ...row,
      'status': 'completed',
      'is_overdue': false,
      'agreed_price': 150,
    });
    expect(task.status, TaskStatus.completed);
    expect(task.isCompleted, isTrue);
    expect(task.agreedPrice, isA<double>());
    expect(task.agreedPrice, 150.0);
    expect(task.isOverdue, isFalse);
  });

  test('copies apartment labels in database order and prevents mutation', () {
    final labels = <dynamic>['9', '10', 'A1'];
    final task = TaskSummary.fromJson({
      ...row,
      'scope': 'apartments',
      'floor_id': null,
      'floor_label': null,
      'title': '3 apartments · Hallway – Painting',
      'apartment_labels': labels,
    });

    labels.clear();
    expect(task.scope, TaskScope.apartments);
    expect(task.apartmentLabels, ['9', '10', 'A1']);
    expect(() => task.apartmentLabels.add('B2'), throwsUnsupportedError);
  });

  test('rejects unknown task statuses', () {
    expect(
      () => TaskSummary.fromJson({...row, 'status': 'cancelled'}),
      throwsFormatException,
    );
  });

  test('rejects unknown scopes', () {
    expect(
      () => TaskSummary.fromJson({...row, 'scope': 'room'}),
      throwsArgumentError,
    );
  });
}
