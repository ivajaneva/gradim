import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/new_task.dart';
import 'package:gradim/models/task_summary.dart';

void main() {
  test('apartment IDs are an immutable snapshot of the selection', () {
    final ids = ['a', 'b'];
    final task = NewTask(
      projectPhaseId: 'p',
      activity: 'Painting',
      scope: TaskScope.apartments,
      apartmentIds: ids,
    );
    ids.clear();
    expect(task.apartmentIds, ['a', 'b']);
    expect(() => task.apartmentIds.add('c'), throwsUnsupportedError);
  });
}
