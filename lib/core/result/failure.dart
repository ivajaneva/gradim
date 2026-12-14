import 'dart:async' show TimeoutException;

import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException, PostgrestException;

/// Why an operation did not succeed.
enum Failure {
  /// No internet, or the server cannot be reached.
  noConnection,

  /// The user is not signed in, or the session has expired.
  notAuthenticated,

  /// Sign-in failed because the email or the password is wrong.
  invalidCredentials,

  /// The database refused the request (row level security).
  noPermission,

  /// The requested record does not exist.
  notFound,

  /// The data breaks a database rule, e.g. a duplicate.
  conflict,

  /// Anything else.
  unknown,
}

/// Turns any error into a [Failure].
Failure failureFromError(Object error) {
  if (error is ClientException ||
      error is TimeoutException ||
      error is AuthRetryableFetchException) {
    return Failure.noConnection;
  }
  if (error is AuthException) {
    return error.code == 'invalid_credentials'
        ? Failure.invalidCredentials
        : Failure.notAuthenticated;
  }
  if (error is PostgrestException) {
    return switch (error.code) {
      '42501' => Failure.noPermission,
      'PGRST301' || 'PGRST303' => Failure.notAuthenticated,
      'PGRST116' => Failure.notFound,
      '23505' || '23503' || '23514' => Failure.conflict,
      _ => Failure.unknown,
    };
  }
  return Failure.unknown;
}
