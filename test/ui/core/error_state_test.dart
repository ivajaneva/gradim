import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/ui/core/error_state.dart';

void main() {
  testWidgets('shows the message and Retry calls back', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ErrorState(
            failure: Failure.noConnection,
            onRetry: () => retries++,
          ),
        ),
      ),
    );

    expect(find.text('No connection to the server.'), findsOneWidget);

    await tester.tap(find.text('Retry'));

    expect(retries, 1);
  });

  testWidgets('a message of the screen replaces the default text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: ErrorState(
            failure: Failure.notFound,
            message: 'Work plan not found.',
            onRetry: () {},
          ),
        ),
      ),
    );

    expect(find.text('Work plan not found.'), findsOneWidget);
    expect(find.text('Something went wrong.'), findsNothing);
  });

  test('each failure has a message', () {
    expect(
      failureMessage(Failure.noConnection),
      'No connection to the server.',
    );
    expect(
      failureMessage(Failure.noPermission),
      'You do not have permission to see this.',
    );
    for (final failure in Failure.values) {
      expect(failureMessage(failure), isNotEmpty);
    }
    expect(failureMessage(Failure.unknown), 'Something went wrong.');
  });
}
