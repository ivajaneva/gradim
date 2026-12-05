import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

const photoBucket = 'photos';
const jpegOptions = FileOptions(contentType: 'image/jpeg');
const _localOrigin = 'http://127.0.0.1:54321';
const _requestTimeout = Duration(seconds: 15);

class LocalHttpClient extends http.BaseClient {
  final _client = IOClient(
    HttpClient()
      ..findProxy = ((_) => 'DIRECT')
      ..connectionTimeout = _requestTimeout,
  );

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.url.origin != _localOrigin || request.url.userInfo.isNotEmpty) {
      throw StateError('Zahteve so dovoljene samo za lokalni Supabase.');
    }
    request.followRedirects = false;
    return _client.send(request).timeout(_requestTimeout);
  }

  @override
  void close() => _client.close();
}

class LocalSupabase {
  LocalSupabase() {
    if (_anonKey.isEmpty ||
        _serviceRoleKey.isEmpty ||
        _anonKey == _serviceRoleKey) {
      throw StateError(
        'Nastavi SUPABASE_ANON_KEY in SUPABASE_SERVICE_ROLE_KEY iz lokalnega Supabase CLI.',
      );
    }
  }

  final _anonKey = Platform.environment['SUPABASE_ANON_KEY'] ?? '';
  final _serviceRoleKey =
      Platform.environment['SUPABASE_SERVICE_ROLE_KEY'] ?? '';
  final _http = LocalHttpClient();
  final _clients = <(SupabaseClient, LocalHttpClient)>[];

  SupabaseClient _newClient(String key) {
    final transport = LocalHttpClient();
    final client = SupabaseClient(
      _localOrigin,
      key,
      httpClient: transport,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      storageOptions: const StorageClientOptions(retryAttempts: 0),
    );
    _clients.add((client, transport));
    return client;
  }

  SupabaseClient anonymousClient() => _newClient(_anonKey);

  SupabaseClient adminClient() => _newClient(_serviceRoleKey);

  Future<SupabaseClient> signIn(String email, String password) async {
    final client = anonymousClient();
    final response = await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    expect(response.user?.role, 'authenticated', reason: 'Prijava: $email');
    final token = response.session?.accessToken;
    expect(token, isNotNull, reason: 'Manjka uporabniška seja.');
    expect(token, isNot(_serviceRoleKey));
    return client;
  }

  // The SDK cannot assign a predetermined UUID when creating a user.
  Future<void> createUser(String id, String email, String password) async {
    final response = await _http.post(
      Uri.parse('$_localOrigin/auth/v1/admin/users'),
      headers: {
        'apikey': _serviceRoleKey,
        'Authorization': 'Bearer $_serviceRoleKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'id': id,
        'email': email,
        'password': password,
        'email_confirm': true,
      }),
    );
    expect(
      response.statusCode,
      200,
      reason: 'Ustvarjanje testnega uporabnika.',
    );
    expect((jsonDecode(response.body) as Map)['id'], id);
  }

  // A raw request body lets us test the exact size and declared MIME type.
  Future<http.Response> sendPhoto(
    SupabaseClient client,
    String path,
    Uint8List bytes, {
    String method = 'POST',
    String contentType = 'image/jpeg',
  }) async {
    final token = client.auth.currentSession?.accessToken;
    if (token == null || token == _serviceRoleKey) {
      throw StateError(
        'Za preverjanje nalaganja je potrebna uporabniška seja.',
      );
    }
    final url = Uri.parse(_localOrigin).replace(
      pathSegments: [
        'storage',
        'v1',
        'object',
        photoBucket,
        ...path.split('/'),
      ],
    );
    final request = http.Request(method, url)
      ..headers.addAll({
        'apikey': _anonKey,
        'Authorization': 'Bearer $token',
        'Content-Type': contentType,
      })
      ..bodyBytes = bytes;
    return http.Response.fromStream(await _http.send(request));
  }

  // Open the URL without API keys or a user session.
  Future<http.Response> downloadLink(String link) {
    final url = Uri.parse(link);
    if (!url.path.startsWith('/storage/v1/object/sign/$photoBucket/') &&
        !url.path.startsWith('/storage/v1/object/public/$photoBucket/')) {
      throw StateError('Povezava mora kazati na fotografijo v shrambi photos.');
    }
    return _http.get(url);
  }

  Future<void> close() async {
    _http.close();
    for (final (client, transport) in _clients) {
      try {
        await client.dispose();
      } finally {
        transport.close();
      }
    }
  }
}
