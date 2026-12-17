import 'package:flutter/material.dart';

import '../../core/result/failure.dart';

/// Text shown to the user for each kind of failure.
String failureMessage(Failure failure) => switch (failure) {
  Failure.noConnection => 'No connection to the server.',
  Failure.noPermission => 'You do not have permission to see this.',
  _ => 'Something went wrong.',
};

/// Shown when loading failed: what went wrong and a Retry button.
class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.failure,
    required this.onRetry,
    this.message,
  });

  final Failure failure;
  final VoidCallback onRetry;

  /// Text for this screen, e.g. "Work plan not found.". Without it the
  /// text comes from [failureMessage].
  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message ?? failureMessage(failure),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
