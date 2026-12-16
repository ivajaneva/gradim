import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/contractor.dart';
import 'package:gradim/repositories/contractor_repository.dart';
import 'package:http/http.dart' as http;

import 'mock_supabase.dart';

void main() {
  late List<http.Request> requests;

  setUp(() => requests = []);

  ContractorRepository repository(List<(int, Object)> responses) =>
      ContractorRepository(mockSupabase(requests, responses));

  test(
    'fetchAll pages through matching names using IDs and relies on RLS',
    () async {
      Map<String, dynamic> row(int i) => {
        'id': i.toString().padLeft(4, '0'),
        'name': 'Alex',
      };
      final result = await repository([
        (200, List.generate(1000, row)),
        (200, [row(1000)]),
      ]).fetchAll();
      final contractors = (result as Success<List<Contractor>>).value;
      expect(contractors.map((c) => c.id).toSet(), hasLength(1001));
      expect(requests, hasLength(2));
      for (final (page, request) in requests.indexed) {
        expect(request.url.path, '/rest/v1/contractor');
        expect(request.method, 'GET');
        expect(request.url.queryParameters, {
          'select': 'id,name,phone,trade',
          'order': 'name.asc.nullslast,id.asc.nullslast',
          'offset': '${page * 1000}',
          'limit': '1000',
        });
      }
    },
  );

  test(
    'fetchAll returns an empty list for a company without contractors',
    () async {
      final result = await repository([(200, [])]).fetchAll();
      expect((result as Success<List<Contractor>>).value, isEmpty);
    },
  );

  test(
    'create sends only form fields and returns the saved contractor',
    () async {
      final fields = {'name': 'Alex', 'phone': '0123', 'trade': 'Painting'};
      final result = await repository([
        (201, {'id': 'new', ...fields}),
      ]).create(name: 'Alex', phone: '0123', trade: 'Painting');
      final contractor = (result as Success<Contractor>).value;
      expect(contractor.id, 'new');
      expect(contractor.phone, '0123');
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.url.path, '/rest/v1/contractor');
      expect(request.url.queryParameters['select'], 'id,name,phone,trade');
      expect(jsonDecode(request.body), fields);
    },
  );

  test('create supports a name without phone or trade', () async {
    final result = await repository([
      (201, {'id': 'new', 'name': 'Alex'}),
    ]).create(name: 'Alex');
    final contractor = (result as Success<Contractor>).value;
    expect(contractor.phone, isNull);
    expect(contractor.trade, isNull);
    expect(jsonDecode(requests.single.body), {
      'name': 'Alex',
      'phone': null,
      'trade': null,
    });
  });

  test('fetch and create propagate permission errors', () async {
    final denied = (403, {'code': '42501', 'message': 'Denied'});
    final repo = repository([denied, denied]);
    expect(
      ((await repo.fetchAll()) as Failed<List<Contractor>>).failure,
      Failure.noPermission,
    );
    expect(
      ((await repo.create(name: 'Alex')) as Failed<Contractor>).failure,
      Failure.noPermission,
    );
  });
}
