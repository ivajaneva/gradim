import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/ui/core/loading_state.dart';

void main() {
  testWidgets('shows a progress indicator', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: LoadingState()),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
