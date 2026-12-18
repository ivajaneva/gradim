import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/models/new_defect.dart';
import 'package:gradim/repositories/defect_repository.dart';
import 'package:http/http.dart' as http;

import '../models/defect_test.dart' as model;
import 'mock_supabase.dart';

void main() {
  detailTests();

  final requests = <http.Request>[];
  setUp(requests.clear);
  DefectRepository repo(List<(int, Object)> responses) =>
      DefectRepository(mockSupabase(requests, responses));

  final photo = Uint8List.fromList([255, 216, 255, 217]);
  final defect = NewDefect(
    id: 'defect-1',
    projectId: 'project-1',
    taskId: 'task-1',
    note: 'Cracked tile',
    severity: DefectSeverity.high,
    apartmentId: 'apt-1',
    dueDate: DateTime(2026, 12, 24),
    photoId: 'photo-1',
  );
  const uploaded = (200, {'Key': 'photos/key', 'Id': 'key'});

  group('fetchAll', () {
    test('signs all photos with one request, newest first', () async {
      final result = await repo([
        (
          200,
          [
            model.row(photo: 'p/defects/a.jpg'),
            model.row(photo: 'p/defects/a.jpg'),
            model.row(photo: null),
          ],
        ),
        (
          200,
          [
            {
              'path': 'p/defects/a.jpg',
              'signedURL': '/signed/a',
              'error': null,
            },
          ],
        ),
      ]).fetchAll(projectId: 'p');

      final defects = (result as Success<List<DefectSummary>>).value;
      expect(defects, hasLength(3));
      expect(defects.first.imageUrl, endsWith('/signed/a'));
      expect(defects.last.imageUrl, isNull);
      final query = requests.first.url.queryParameters;
      expect(requests.first.url.path, '/rest/v1/defect_overview');
      expect(query['project_id'], 'eq.p');
      expect(query['order'], startsWith('created_at.desc'));
      // The same path is signed once.
      expect(jsonDecode(requests.last.body)['paths'], ['p/defects/a.jpg']);
      expect(jsonDecode(requests.last.body)['expiresIn'], 3600);
    });

    test('the Defects tab reads all projects, without photos', () async {
      final result = await repo([
        (200, [model.row(photo: null)]),
      ]).fetchAll();

      expect(result, isA<Success<List<DefectSummary>>>());
      expect(requests.single.url.queryParameters['project_id'], isNull);
    });

    test('a failed request returns a failure', () async {
      final result = await repo([
        (401, {'code': 'PGRST301', 'message': 'expired'}),
      ]).fetchAll();
      expect(
        (result as Failed<List<DefectSummary>>).failure,
        Failure.notAuthenticated,
      );
    });
  });

  test('fetchTaskApartmentIds reads task_by_apartment', () async {
    final result = await repo([
      (
        200,
        [
          {'apartment_id': 'a1'},
          {'apartment_id': 'a2'},
        ],
      ),
    ]).fetchTaskApartmentIds('task-1');

    expect((result as Success<Set<String>>).value, {'a1', 'a2'});
    expect(requests.single.url.path, '/rest/v1/task_by_apartment');
    expect(requests.single.url.queryParameters['task_id'], 'eq.task-1');
  });

  group('report', () {
    test('uploads the photo, then saves everything with one call', () async {
      final result = await repo([uploaded, (200, 'defect-1')])
          .report(defect, photo: photo);

      expect((result as Success<String>).value, 'defect-1');
      expect(
        requests.first.url.path,
        endsWith('/object/photos/project-1/defects/photo-1.jpg'),
      );
      // A retry replaces the same file instead of failing.
      expect(requests.first.headers['x-upsert'], 'true');
      expect(requests.last.url.path, '/rest/v1/rpc/report_defect');
      expect(jsonDecode(requests.last.body), {
        'p_defect_id': 'defect-1',
        'p_task_id': 'task-1',
        'p_note': 'Cracked tile',
        'p_severity': 'high',
        'p_apartment_id': 'apt-1',
        'p_due_date': '2026-12-24',
        'p_photo_id': 'photo-1',
      });
    });

    test('without a photo nothing is uploaded', () async {
      final result = await repo([(200, 'defect-1')]).report(defect);

      expect(result, isA<Success<String>>());
      expect(requests.single.url.path, '/rest/v1/rpc/report_defect');
      expect(jsonDecode(requests.single.body)['p_photo_id'], isNull);
    });

    test('removes the photo when the database rejects the defect', () async {
      final result = await repo([
        uploaded,
        (400, {'code': '22023', 'message': 'not covered'}),
        (
          200,
          [
            {'name': 'project-1/defects/photo-1.jpg'},
          ],
        ),
      ]).report(defect, photo: photo);

      expect(result, isA<Failed<String>>());
      expect(requests.last.method, 'DELETE');
      expect(jsonDecode(requests.last.body)['prefixes'], [
        'project-1/defects/photo-1.jpg',
      ]);
    });

    test('keeps the photo when the response is lost', () async {
      final result = await repo([uploaded, (0, http.ClientException('lost'))])
          .report(defect, photo: photo);

      expect((result as Failed<String>).failure, Failure.noConnection);
      expect(requests.map((r) => r.method), ['POST', 'POST']);
    });

    test('a failed upload does not save the defect', () async {
      final result = await repo([
        (403, {'statusCode': '403', 'error': 'Forbidden', 'message': 'no'}),
      ]).report(defect, photo: photo);

      expect(result, isA<Failed<String>>());
      expect(requests, hasLength(1));
    });

    test('rejects empty and oversized photos before upload', () async {
      for (final size in [0, DefectRepository.maxPhotoBytes + 1]) {
        expect(
          await repo([]).report(defect, photo: Uint8List(size)),
          isA<Failed<String>>(),
        );
      }
      expect(requests, isEmpty);
    });
  });
}

void detailTests() {
  final requests = <http.Request>[];
  setUp(requests.clear);
  DefectRepository repo(List<(int, Object)> responses) =>
      DefectRepository(mockSupabase(requests, responses));

  group('fetchDetail', () {
    test('reads the defect, all photos and the history', () async {
      final result = await repo([
        (200, model.row(photo: 'p/defects/a.jpg')),
        (
          200,
          [
            {'storage_path': 'p/defects/a.jpg'},
            {'storage_path': 'p/defects/b.jpg'},
          ],
        ),
        (
          200,
          [
            {
              'id': 'e1',
              'new_status': 'open',
              'entry': 'Defect reported.',
              'created_at': '2026-12-07T15:58:00Z',
              'author': {'full_name': 'Ana Stanković'},
            },
            {
              'id': 'e2',
              'new_status': null,
              'entry': 'Comes on Tuesday',
              'created_at': '2026-12-08T08:10:00Z',
              'author': null,
            },
          ],
        ),
        (
          200,
          [
            {
              'path': 'p/defects/a.jpg',
              'signedURL': '/signed/a',
              'error': null,
            },
            {'path': 'p/defects/b.jpg', 'signedURL': null, 'error': 'missing'},
          ],
        ),
      ]).fetchDetail('defect-1');

      final detail = (result as Success<DefectDetail>).value;
      expect(detail.summary.imageUrl, endsWith('/signed/a'));
      // A photo without a link is left out.
      expect(detail.photoUrls, [endsWith('/signed/a')]);
      expect(detail.events.map((e) => e.newStatus), [DefectStatus.open, null]);
      expect(detail.events.first.authorName, 'Ana Stanković');
      expect(detail.events.last.authorName, isNull);
      expect(requests[1].url.queryParameters['defect_id'], 'eq.defect-1');
      expect(requests[2].url.path, '/rest/v1/defect_event');
    });

    test('an unknown defect is not found', () async {
      final result = await repo([
        (406, {'code': 'PGRST116', 'message': '0 rows'}),
        (200, <Object>[]),
        (200, <Object>[]),
      ]).fetchDetail('other');
      expect(result, isA<Failed<DefectDetail>>());
    });
  });

  group('changeStatus', () {
    test('sends the status the user saw', () async {
      final result = await repo([(204, '')]).changeStatus(
        'defect-1',
        from: DefectStatus.inRepair,
        to: DefectStatus.resolved,
      );

      expect(result, isA<Success<void>>());
      expect(requests.single.url.path, '/rest/v1/rpc/change_defect_status');
      expect(jsonDecode(requests.single.body), {
        'p_defect_id': 'defect-1',
        'p_from': 'in_repair',
        'p_to': 'resolved',
        'p_note': null,
      });
    });

    test('a status changed by someone else is a conflict', () async {
      final result =
          await repo([
            (400, {'code': '40001', 'message': 'changed'}),
          ]).changeStatus(
            'defect-1',
            from: DefectStatus.open,
            to: DefectStatus.reported,
          );
      expect((result as Failed<void>).failure, Failure.conflict);
    });
  });

  group('addEntry', () {
    final photo = Uint8List.fromList([255, 216, 255, 217]);

    test('a note is saved without an upload', () async {
      await repo([(204, '')]).addEntry(
        'project-1',
        'defect-1',
        note: 'Comes on Tuesday',
        entryId: 'entry-1',
      );

      expect(requests.single.url.path, '/rest/v1/rpc/add_defect_entry');
      expect(jsonDecode(requests.single.body), {
        'p_defect_id': 'defect-1',
        'p_entry_id': 'entry-1',
        'p_note': 'Comes on Tuesday',
        'p_with_photo': false,
      });
    });

    test('a photo is uploaded first, a retry replaces it', () async {
      final result = await repo([
        (200, {'Key': 'photos/key', 'Id': 'key'}),
        (204, ''),
      ]).addEntry('project-1', 'defect-1', photo: photo, entryId: 'photo-1');

      expect(result, isA<Success<void>>());
      expect(
        requests.first.url.path,
        endsWith('/object/photos/project-1/defects/photo-1.jpg'),
      );
      expect(requests.first.headers['x-upsert'], 'true');
      expect(jsonDecode(requests.last.body)['p_entry_id'], 'photo-1');
      expect(jsonDecode(requests.last.body)['p_with_photo'], true);
    });

    test('removes the photo when the database rejects it', () async {
      final result = await repo([
        (200, {'Key': 'photos/key', 'Id': 'key'}),
        (400, {'code': '42501', 'message': 'no access'}),
        (
          200,
          [
            {'name': 'project-1/defects/photo-1.jpg'},
          ],
        ),
      ]).addEntry('project-1', 'defect-1', photo: photo, entryId: 'photo-1');

      expect(result, isA<Failed<void>>());
      expect(requests.last.method, 'DELETE');
    });
  });
}
