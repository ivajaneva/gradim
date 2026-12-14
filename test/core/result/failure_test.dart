import 'dart:async' show TimeoutException;

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AuthApiException,
        AuthException,
        AuthRetryableFetchException,
        PostgrestException;

PostgrestException _dbError(String code) =>
    PostgrestException(message: 'database error', code: code);

void main() {
  group('failureFromError', () {
    test('network errors are noConnection', () {
      expect(failureFromError(ClientException('offline')), Failure.noConnection);
      expect(failureFromError(TimeoutException('slow')), Failure.noConnection);
    });

    test('auth network errors are noConnection', () {
      expect(
        failureFromError(AuthRetryableFetchException(message: 'offline')),
        Failure.noConnection,
      );
    });

    test('wrong email or password is invalidCredentials', () {
      expect(
        failureFromError(
          const AuthApiException('Invalid login credentials',
              statusCode: '400', code: 'invalid_credentials'),
        ),
        Failure.invalidCredentials,
      );
    });

    test('auth errors are notAuthenticated', () {
      expect(
        failureFromError(const AuthApiException('expired', code: 'session_expired')),
        Failure.notAuthenticated,
      );
      expect(failureFromError(AuthException('expired')), Failure.notAuthenticated);
      expect(failureFromError(_dbError('PGRST301')), Failure.notAuthenticated);
      expect(failureFromError(_dbError('PGRST303')), Failure.notAuthenticated);
    });

    test('permission denied is noPermission', () {
      expect(failureFromError(_dbError('42501')), Failure.noPermission);
    });

    test('missing row is notFound', () {
      expect(failureFromError(_dbError('PGRST116')), Failure.notFound);
    });

    test('broken database rules are conflict', () {
      expect(failureFromError(_dbError('23505')), Failure.conflict);
      expect(failureFromError(_dbError('23503')), Failure.conflict);
      expect(failureFromError(_dbError('23514')), Failure.conflict);
    });

    test('anything else is unknown', () {
      expect(failureFromError(_dbError('99999')), Failure.unknown);
      expect(failureFromError(Exception('boom')), Failure.unknown);
    });
  });

  group('guard', () {
    test('returns Success when the action works', () async {
      final result = await guard(() async => 42);

      expect(result, isA<Success<int>>());
      expect((result as Success<int>).value, 42);
    });

    test('returns Failed instead of throwing', () async {
      final result = await guard<int>(
        () async => throw ClientException('offline'),
      );

      expect(result, isA<Failed<int>>());
      expect((result as Failed<int>).failure, Failure.noConnection);
    });
  });
}