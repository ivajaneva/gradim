import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/new_task.dart';
import 'package:gradim/models/task_detail.dart';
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
  test(
    'fetchDetail reads one overview row including the completion fields',
    () async {
      final requests = <http.Request>[];
      final repo = TaskRepository(
        mockSupabase(requests, [
          (
            200,
            {
              ..._task(1),
              'created_at': '2026-01-01T10:00:00Z',
              'completed_at': '2026-01-02T10:00:00Z',
              'completion_note': 'Checked',
            },
          ),
        ]),
      );
      final detail =
          (await repo.fetchDetail('task-1') as Success<TaskDetail>).value;
      expect(detail.summary.taskId, 'task-1');
      expect(detail.completedAt, DateTime.utc(2026, 1, 2, 10));
      expect(detail.completionNote, 'Checked');
      expect(requests.single.url.path, '/rest/v1/task_overview');
      expect(requests.single.url.queryParameters['task_id'], 'eq.task-1');
    },
  );

  test(
    'updates only status, then completes with a single patch per call',
    () async {
      final requests = <http.Request>[];
      final repo = TaskRepository(
        mockSupabase(requests, [
          for (final status in [
            'not_started',
            'in_progress',
            'completed',
            'completed',
          ])
            (200, {'id': 't', 'status': status}),
        ]),
      );
      expect(
        await repo.updateStatus('t', TaskStatus.notStarted),
        isA<Success<void>>(),
      );
      expect(
        await repo.updateStatus('t', TaskStatus.inProgress),
        isA<Success<void>>(),
      );
      expect(await repo.complete('t', note: 'Done'), isA<Success<void>>());
      expect(await repo.complete('t'), isA<Success<void>>());
      for (final r in requests) {
        expect(r.method, 'PATCH');
        expect(r.url.path, '/rest/v1/task');
        expect(r.url.queryParameters['id'], 'eq.t');
      }
      expect(requests.map((r) => jsonDecode(r.body)), [
        {'status': 'not_started'},
        {'status': 'in_progress'},
        {'status': 'completed', 'completion_note': 'Done'},
        {'status': 'completed', 'completion_note': null},
      ]);
    },
  );

  test('rejects missing and mismatched update confirmations', () async {
    final repo = TaskRepository(
      mockSupabase([], [
        (406, {'code': 'PGRST116', 'message': 'No row'}),
        (200, {'id': 'other', 'status': 'completed'}),
      ]),
    );
    expect(
      (await repo.complete('t') as Failed<void>).failure,
      Failure.notFound,
    );
    expect(await repo.complete('t'), isA<Failed<void>>());
  });

  group('create', () {
    const taskId = '70000000-0000-0000-0000-000000000123';
    const ids = [
      '80000000-0000-0000-0000-000000000001',
      '80000000-0000-0000-0000-000000000002',
    ];

    Future<Map<String, dynamic>> create(NewTask task) async {
      final requests = <http.Request>[];
      final repo = TaskRepository(mockSupabase(requests, [(200, taskId)]));
      final result = await repo.create(task);
      expect((result as Success<String>).value, taskId);
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/rest/v1/rpc/create_task');
      return jsonDecode(request.body) as Map<String, dynamic>;
    }

    test(
      'maps apartment UUIDs, optional details and a calendar date',
      () async {
        final params = await create(
          NewTask(
            projectPhaseId: 'phase',
            activity: 'Tiling',
            scope: TaskScope.apartments,
            apartmentIds: ids,
            roomTypeId: 'room',
            contractorId: 'contractor',
            agreedPrice: 1234.50,
            dueDate: DateTime(2027, 1, 2, 0, 15),
          ),
        );
        expect(params, {
          'p_project_phase_id': 'phase',
          'p_activity': 'Tiling',
          'p_scope': 'apartments',
          'p_floor_id': null,
          'p_apartment_ids': ids,
          'p_room_type_id': 'room',
          'p_contractor_id': 'contractor',
          'p_agreed_price': 1234.50,
          'p_due_date': '2027-01-02',
        });
      },
    );

    test('building tasks preserve nulls and an empty selection', () async {
      final params = await create(
        NewTask(
          projectPhaseId: 'phase',
          activity: 'Painting',
          scope: TaskScope.building,
        ),
      );
      expect(params, {
        'p_project_phase_id': 'phase',
        'p_activity': 'Painting',
        'p_scope': 'building',
        'p_floor_id': null,
        'p_apartment_ids': [],
        'p_room_type_id': null,
        'p_contractor_id': null,
        'p_agreed_price': null,
        'p_due_date': null,
      });
    });

    test('floor tasks send a floor ID and preserve zero price', () async {
      final params = await create(
        NewTask(
          projectPhaseId: 'phase',
          activity: 'Painting',
          scope: TaskScope.floor,
          floorId: 'floor',
          agreedPrice: 0,
        ),
      );
      expect(params['p_scope'], 'floor');
      expect(params['p_floor_id'], 'floor');
      expect(params['p_apartment_ids'], isEmpty);
      expect(params['p_agreed_price'], 0);
    });

    test('propagates a rejected task without a second write', () async {
      final requests = <http.Request>[];
      final repo = TaskRepository(
        mockSupabase(requests, [
          (403, {'code': '42501', 'message': 'Denied'}),
        ]),
      );
      final result = await repo.create(
        NewTask(
          projectPhaseId: 'phase',
          activity: 'Painting',
          scope: TaskScope.building,
        ),
      );
      expect((result as Failed<String>).failure, Failure.noPermission);
      expect(requests, hasLength(1));
    });
  });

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
