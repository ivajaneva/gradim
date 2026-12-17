import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Exercise the Supabase query builder without connecting to a database.
/// Inspect requests after the call so guard cannot catch test assertions.
SupabaseClient mockSupabase(
  List<http.Request> requests,
  List<(int, Object)> responses,
) {
  final client = SupabaseClient(
    'https://gradim.test',
    'test-key',
    httpClient: MockClient((request) async {
      requests.add(request);
      final (status, body) = responses[requests.length - 1];
      if (body is Exception) throw body;
      final data = body is Object Function(http.Request) ? body(request) : body;
      return http.Response(
        jsonEncode(data),
        status,
        request: request,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );
  addTearDown(client.dispose);
  return client;
}
