import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/building_floor.dart';

void main() {
  test('reads floor order separately from the display label', () {
    final floor = BuildingFloor.fromJson({
      'id': 'f',
      'project_id': 'p',
      'label': 'Ground floor',
      'sort_order': 0,
    });
    expect(floor.id, 'f');
    expect(floor.projectId, 'p');
    expect(floor.label, 'Ground floor');
    expect(floor.sortOrder, 0);
  });
}
