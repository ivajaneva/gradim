import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:http/http.dart' as http;

import 'mock_supabase.dart';

void main() {
  test('fetchForProject includes inactive phases and hidden names in project order', () async {
    final requests = <http.Request>[];
    final repository = PhaseRepository(
      mockSupabase(requests, [
        (
          200,
          [
            {
              'id': 'phase-1',
              'project_id': 'project-1',
              'phase_id': 'catalogue-1',
              'sort_order': 1,
              'is_active': true,
              'phase': {'name': 'Tiling'},
            },
            {
              'id': 'phase-2',
              'project_id': 'project-1',
              'phase_id': 'catalogue-2',
              'sort_order': 2,
              'is_active': false,
              'phase': null,
            },
          ],
        ),
      ]),
    );

    final result = await repository.fetchForProject('project-1');

    final request = requests.single;
    expect(request.method, 'GET');
    expect(request.url.path, '/rest/v1/project_phase');
    final query = request.url.queryParameters;
    expect(query['project_id'], 'eq.project-1');
    expect(query['select'], contains('phase(name)'));
    expect(query.containsKey('is_active'), isFalse);
    expect(query['order'], 'sort_order.asc.nullslast,id.asc.nullslast');
    final phases = (result as Success<List<ProjectPhase>>).value;
    expect(phases.map((phase) => phase.isActive), [true, false]);
    expect(phases.map((phase) => phase.name), ['Tiling', null]);
  });

  group('setActive', () {
    Future<Result<void>> deactivate(int status, Object body) async {
      final requests = <http.Request>[];
      final repository = PhaseRepository(
        mockSupabase(requests, [(status, body)]),
      );

      final result = await repository.setActive('phase-1', false);

      final request = requests.single;
      expect(request.method, 'PATCH');
      expect(request.url.path, '/rest/v1/project_phase');
      expect(request.url.queryParameters['id'], 'eq.phase-1');
      expect(request.url.queryParameters['select'], 'id,is_active');
      expect(request.headers['accept'], 'application/vnd.pgrst.object+json');
      expect(jsonDecode(request.body), {'is_active': false});
      return result;
    }

    test('updates only is_active and confirms the returned phase', () async {
      final result = await deactivate(200, {
        'id': 'phase-1',
        'is_active': false,
      });
      expect(result, isA<Success<void>>());
    });

    test('returns notFound when no phase was updated', () async {
      final result = await deactivate(406, {
        'code': 'PGRST116',
        'message': 'No rows',
      });
      expect((result as Failed<void>).failure, Failure.notFound);
    });

    test(
      'rejects a returned value different from the requested value',
      () async {
        final result = await deactivate(200, {
          'id': 'phase-1',
          'is_active': true,
        });
        expect((result as Failed<void>).failure, Failure.unknown);
      },
    );

    test('returns noPermission when the database denies the update', () async {
      final result = await deactivate(403, {
        'code': '42501',
        'message': 'Permission denied',
      });
      expect((result as Failed<void>).failure, Failure.noPermission);
    });
  });
}
