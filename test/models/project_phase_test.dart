import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/project_phase.dart';

void main() {
  const row = {
    'id': 'project-phase-1',
    'project_id': 'project-1',
    'phase_id': 'phase-1',
    'phase': {'name': 'Tiling'},
    'sort_order': 14,
    'is_active': true,
  };

  test('maps project-specific fields and the nested catalogue name', () {
    final phase = ProjectPhase.fromJson(row);

    expect(phase.id, 'project-phase-1');
    expect(phase.projectId, 'project-1');
    expect(phase.phaseId, 'phase-1');
    expect(phase.name, 'Tiling');
    expect(phase.sortOrder, 14);
    expect(phase.isActive, isTrue);
  });

  test('preserves inactive phases', () {
    final phase = ProjectPhase.fromJson({...row, 'is_active': false});
    expect(phase.isActive, isFalse);
  });

  test('keeps the project phase when its catalogue entry is hidden', () {
    final phase = ProjectPhase.fromJson({...row, 'phase': null});
    expect(phase.name, isNull);
    expect(phase.phaseId, 'phase-1');
  });
}
