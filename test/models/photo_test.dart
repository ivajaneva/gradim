import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/models/photo.dart';

void main() {
  test('maps a defect photo with a deleted author', () {
    final photo = Photo.fromJson({
      'id': 'id',
      'task_id': null,
      'defect_id': 'd',
      'author_id': null,
      'storage_path': 'p/defects/id.jpg',
      'created_at': '2026-03-01T10:00:00Z',
    });
    expect(photo.id, 'id');
    expect(photo.authorId, isNull);
    expect(photo.taskId, isNull);
    expect(photo.defectId, 'd');
    expect(photo.storagePath, 'p/defects/id.jpg');
    expect(photo.createdAt, DateTime.utc(2026, 3, 1, 10));
  });
}
