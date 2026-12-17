import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/apartment.dart';
import 'package:gradim/models/building_floor.dart';
import 'package:gradim/repositories/building_repository.dart';
import 'package:http/http.dart' as http;

import 'mock_supabase.dart';

Map<String, dynamic> _apartment(String id, String label, int order) => {
  'id': id,
  'label': label,
  'floor_id': 'floor-$order',
  'floor': {'sort_order': order},
};

void main() {
  late List<http.Request> requests;

  setUp(() => requests = []);

  BuildingRepository repository(List<(int, Object)> responses) =>
      BuildingRepository(mockSupabase(requests, responses));

  test(
    'fetchFloors scopes and orders every page by project, sort order and ID',
    () async {
      Map<String, dynamic> floor(int i) => {
        'id': 'f$i',
        'project_id': 'p',
        'label': 'Level $i',
        'sort_order': i,
      };
      final result = await repository([
        (200, List.generate(1000, floor)),
        (200, [floor(1000)]),
      ]).fetchFloors('p');
      final floors = (result as Success<List<BuildingFloor>>).value;
      expect(floors.map((f) => f.id), List.generate(1001, (i) => 'f$i'));
      expect(requests, hasLength(2));
      for (final (page, request) in requests.indexed) {
        expect(request.url.path, '/rest/v1/floor');
        final query = request.url.queryParameters;
        expect(query['project_id'], 'eq.p');
        expect(query['order'], 'sort_order.asc.nullslast,id.asc.nullslast');
        expect(query['offset'], '${page * 1000}');
        expect(query['limit'], '1000');
      }
    },
  );

  test(
    'fetchApartments matches floor, numeric, text and UUID ordering',
    () async {
      // Input is in database label and ID order.
      final result = await repository([
        (
          200,
          [
            _apartment('a', '02', 1),
            _apartment('b', '1', 2),
            _apartment('c', '10', 1),
            _apartment('d', '2', 1),
            _apartment('e', '2', 2),
            _apartment('f', '9999999999999999999999', 1),
            _apartment('g', 'A', 1),
            _apartment('h', 'B-10', 1),
          ],
        ),
      ]).fetchApartments('p');
      final apartments = (result as Success<List<Apartment>>).value;
      expect(apartments.map((a) => a.id), [
        'a',
        'd',
        'c',
        'f',
        'g',
        'h',
        'b',
        'e',
      ]);
      expect(apartments.first.label, '02');
    },
  );

  test(
    'apartments are project scoped and sorted across page boundaries',
    () async {
      final result = await repository([
        (200, List.generate(1000, (i) => _apartment('a$i', '${1000 + i}', 1))),
        (200, [_apartment('last', '2', 1)]),
      ]).fetchApartments('p');
      final apartments = (result as Success<List<Apartment>>).value;
      expect(apartments, hasLength(1001));
      expect(apartments.first.id, 'last');
      expect(apartments.last.id, 'a999');
      expect(requests, hasLength(2));
      for (final (page, request) in requests.indexed) {
        expect(request.url.path, '/rest/v1/apartment');
        final query = request.url.queryParameters;
        expect(query['select'], 'id,floor_id,label,floor!inner(sort_order)');
        expect(query['floor.project_id'], 'eq.p');
        expect(query['order'], 'label.asc.nullslast,id.asc.nullslast');
        expect(query['offset'], '${page * 1000}');
        expect(query['limit'], '1000');
      }
    },
  );

  test('empty projects return empty lists', () async {
    final repo = repository([(200, []), (200, [])]);
    expect(
      ((await repo.fetchFloors('p')) as Success<List<BuildingFloor>>).value,
      isEmpty,
    );
    expect(
      ((await repo.fetchApartments('p')) as Success<List<Apartment>>).value,
      isEmpty,
    );
  });

  test('errors do not return partial lists', () async {
    final denied = (403, {'code': '42501', 'message': 'Denied'});
    final repo = repository([
      denied,
      (200, List.generate(1000, (i) => _apartment('a$i', '$i', 1))),
      denied,
    ]);
    expect(
      ((await repo.fetchFloors('p')) as Failed<List<BuildingFloor>>).failure,
      Failure.noPermission,
    );
    expect(
      ((await repo.fetchApartments('p')) as Failed<List<Apartment>>).failure,
      Failure.noPermission,
    );
  });
}
