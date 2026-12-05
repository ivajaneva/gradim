import 'package:flutter/foundation.dart' show debugPrint;

import 'failure.dart';

/// The outcome of an operation: a value or a [Failure].
sealed class Result<T> {
  const Result();
}

/// The operation succeeded and returned [value].
final class Success<T> extends Result<T> {
  const Success(this.value);

  final T value;
}

/// The operation failed because of [failure].
final class Failed<T> extends Result<T> {
  const Failed(this.failure);

  final Failure failure;
}

/// Runs [action] and returns its value as [Success],
/// or the error as [Failed] instead of throwing.
Future<Result<T>> guard<T>(Future<T> Function() action) async {
  try {
    return Success(await action());
  } catch (error) {
    debugPrint('Request failed: $error');
    return Failed(failureFromError(error));
  }
}