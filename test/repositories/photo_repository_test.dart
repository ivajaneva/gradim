import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/photo.dart';
import 'package:gradim/repositories/photo_repository.dart';
import 'package:http/http.dart' as http;

import 'mock_supabase.dart';

void main() {
  const uploaded = (200, {'Key': 'photos/key', 'Id': 'key'});
  const denied = (403, {'message': 'denied', 'code': '42501'});
  final bytes = Uint8List.fromList([255, 216, 255, 217]);
  final requests = <http.Request>[];
  setUp(requests.clear);
  PhotoRepository repo(List<(int, Object)> responses) =>
      PhotoRepository(mockSupabase(requests, responses));
  Map<String, dynamic> saved(http.Request request) => {
    ...jsonDecode(request.body) as Map<String, dynamic>,
    'author_id': 'a',
    'created_at': '2026-01-01T10:00:00Z',
  };

  test(
    'filters and paginates newest first with a stable tie breaker',
    () async {
      final row = {
        'id': 'i',
        'task_id': 't',
        'created_at': '2026-01-01T10:00:00Z',
        'storage_path': 'path',
      };
      final result = await repo([(200, List.filled(1000, row)), (200, [])])
          .fetchForTask('t');
      expect((result as Success<List<Photo>>).value, hasLength(1000));
      expect(requests.last.url.queryParameters['offset'], '1000');
      expect(requests.first.url.queryParameters['task_id'], 'eq.t');
      expect(
        requests.first.url.queryParameters['order'],
        startsWith('created_at.desc'),
      );
      expect(requests.first.url.queryParameters['order'], contains(',id.'));
    },
  );

  test('signs the private object for one hour', () async {
    final result = await repo([
      (200, {'signedURL': '/object/sign/photos/path?token=x'}),
    ]).createSignedUrl('path');
    expect((result as Success<String>).value, contains('token=x'));
    expect(jsonDecode(requests.single.body)['expiresIn'], 3600);
    expect(requests.single.url.path, endsWith('/object/sign/photos/path'));
  });

  test('rejects empty and oversized files before upload', () async {
    for (final size in [0, 5242881]) {
      expect(
        await repo([]).uploadTaskPhoto('p', 't', Uint8List(size)),
        isA<Failed<Photo>>(),
      );
    }
    expect(requests, isEmpty);
  });

  test(
    'uploads a JPEG then registers the same UUID without supplying an author',
    () async {
      final result = await repo([uploaded, (201, saved)])
          .uploadTaskPhoto('p', 't', Uint8List(5242880));
      final photo = (result as Success<Photo>).value;
      expect(
        photo.id,
        matches(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      );
      expect(photo.authorId, 'a');
      expect(photo.storagePath, 'p/tasks/${photo.id}.jpg');
      expect(
        requests.first.url.path,
        endsWith('/object/photos/${photo.storagePath}'),
      );
      expect(requests.first.headers['x-upsert'], 'false');
      expect(latin1.decode(requests.first.bodyBytes), contains('image/jpeg'));
      expect(requests.last.url.path, '/rest/v1/photo');
      expect(jsonDecode(requests.last.body), {
        'id': photo.id,
        'task_id': 't',
        'storage_path': photo.storagePath,
      });
    },
  );

  for (final cleanup in [
    (
      200,
      [
        {'name': 'file'},
      ],
    ),
    (403, {'statusCode': '403', 'error': 'Forbidden', 'message': 'denied'}),
  ]) {
    test(
      'preserves metadata rejection with cleanup response ${cleanup.$1}',
      () async {
        final result = await repo([uploaded, denied, cleanup])
            .uploadTaskPhoto('p', 't', bytes);
        expect((result as Failed<Photo>).failure, Failure.noPermission);
        expect(requests.last.method, 'DELETE');
        expect(jsonDecode(requests.last.body)['prefixes'], [
          jsonDecode(requests[1].body)['storage_path'],
        ]);
      },
    );
  }

  test('recovers a committed insert after a lost response', () async {
    final result = await repo([
      uploaded,
      (0, http.ClientException('lost')),
      (200, (http.Request request) => [saved(requests[1])]),
    ]).uploadTaskPhoto('p', 't', bytes);
    final photo = (result as Success<Photo>).value;
    expect(requests.last.url.queryParameters['id'], 'eq.${photo.id}');
    expect(requests.map((r) => r.method), ['POST', 'POST', 'GET']);
  });

  test('does not delete on inconclusive verification', () async {
    final result = await repo([
      uploaded,
      (0, http.ClientException('lost')),
      (200, []),
    ]).uploadTaskPhoto('p', 't', bytes);
    expect((result as Failed<Photo>).failure, Failure.noConnection);
    expect(requests.map((r) => r.method), ['POST', 'POST', 'GET']);
  });

  test('failed upload never writes metadata', () async {
    expect(
      await repo([
        (403, {'statusCode': '403', 'message': 'denied', 'error': 'Forbidden'}),
      ]).uploadTaskPhoto('p', 't', bytes),
      isA<Failed<Photo>>(),
    );
    expect(requests, hasLength(1));
  });
}
