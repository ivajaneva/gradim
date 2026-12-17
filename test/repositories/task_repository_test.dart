import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:http/http.dart' as http;

import 'mock_supabase.dart';

Map<String, dynamic> _task(int index) => {
  'task_id': 'task-$index',
  'project_id': 'project-1',
  'project_phase_id': 'phase-1',
  'scope': 'building',
  'activity': 'Painting',
  'status': 'completed',
  'title': 'Entire building – Painting',
  'is_overdue': false,
  'apartment_labels': [],
};

void main() {
  group('fetchForProject', () {
    Future<Result<List<TaskSummary>>> fetch(
      List<(int, Object)> responses,
    ) async {
      final requests = <http.Request>[];
      final repository = TaskRepository(mockSupabase(requests, responses));

      final result = await repository.fetchForProject('project-1');

      expect(requests, hasLength(responses.length));
      for (final (page, request) in requests.indexed) {
        expect(request.method, 'GET');
        expect(request.url.path, '/rest/v1/task_overview');
        final query = request.url.queryParameters;
        expect(query['project_id'], 'eq.project-1');
        expect(query.containsKey('is_active'), isFalse);
        expect(query['select']!.split(','), hasLength(20));
        expect(query['order'], 'task_id.asc.nullslast');
        expect(query['offset'], (page * 1000).toString());
        expect(query['limit'], '1000');
      }
      return result;
    }

    test('returns an empty list for a project without tasks', () async {
      final result = await fetch([(200, [])]);
      expect((result as Success<List<TaskSummary>>).value, isEmpty);
    });

    test('checks for another page after exactly 1000 tasks', () async {
      final result = await fetch([
        (200, List.generate(1000, _task)),
        (200, []),
      ]);
      final tasks = (result as Success<List<TaskSummary>>).value;
      expect(
        tasks.map((task) => task.taskId),
        List.generate(1000, (i) => 'task-$i'),
      );
    });

    test(
      'combines 1001 tasks across pages without gaps or duplicates',
      () async {
        final result = await fetch([
          (200, List.generate(1000, _task)),
          (200, [_task(1000)]),
        ]);
        final tasks = (result as Success<List<TaskSummary>>).value;
        expect(
          tasks.map((task) => task.taskId),
          List.generate(1001, (i) => 'task-$i'),
        );
      },
    );

    test(
      'returns a failure instead of partial data if the second page fails',
      () async {
        final result = await fetch([
          (200, List.generate(1000, _task)),
          (403, {'code': '42501', 'message': 'Permission denied'}),
        ]);
        expect(
          (result as Failed<List<TaskSummary>>).failure,
          Failure.noPermission,
        );
      },
    );
  });
}
