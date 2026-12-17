import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_summary.dart';
import 'package:gradim/repositories/project_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Map<String, dynamic> row({int total = 4, int completed = 1, String? image}) => {
  'project_id': 'project-1',
  'name': 'Liman 4',
  'type': 'residential_building',
  'address': 'Novi Sad',
  'image_path': image,
  'total_tasks': total,
  'completed_tasks': completed,
  'in_progress_tasks': 2,
  'not_started_tasks': 1,
  'overdue_tasks': 2,
  'days_late': 3,
  'engineer_count': 1,
  'phases_in_progress': ['Tiling'],
  'floor_count': 5,
  'apartment_count': 24,
};

void main() {
  test('progress is the completed share, 0 without tasks', () {
    expect(ProjectSummary.fromJson(row()).progress, 0.25);
    expect(ProjectSummary.fromJson(row(total: 0, completed: 0)).progress, 0);
  });

  test('fetchSummaries signs all cover photos with one request', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://gradim.test',
      'test-key',
      httpClient: MockClient((request) async {
        requests.add(request);
        final body = request.url.path.startsWith('/storage')
            ? [
                {
                  'path': 'a/cover.jpg',
                  'signedURL': '/signed/a',
                  'error': null,
                },
                {
                  'path': 'b/cover.jpg',
                  'signedURL': '/signed/b',
                  'error': null,
                },
              ]
            : [row(image: 'a/cover.jpg'), row(image: 'b/cover.jpg'), row()];
        return http.Response(
          jsonEncode(body),
          200,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(client.dispose);

    final result = await ProjectRepository(client).fetchSummaries();

    final projects = (result as Success<List<ProjectSummary>>).value;
    expect(projects[0].imageUrl, endsWith('/signed/a'));
    expect(projects[1].imageUrl, endsWith('/signed/b'));
    expect(projects.last.imageUrl, isNull);
    expect(requests, hasLength(2));
  });

  test('fetchSummaries returns a failure when the request fails', () async {
    final client = SupabaseClient(
      'https://gradim.test',
      'test-key',
      httpClient: MockClient(
        (request) async => http.Response(
          jsonEncode({'message': 'boom'}),
          400,
          request: request,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      ),
    );
    addTearDown(client.dispose);

    final result = await ProjectRepository(client).fetchSummaries();

    expect(result, isA<Failed<List<ProjectSummary>>>());
  });
}
