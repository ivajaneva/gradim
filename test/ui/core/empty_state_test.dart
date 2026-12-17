import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/ui/core/empty_state.dart';

void main() {
  testWidgets('shows the icon, title and message', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: EmptyState(
            icon: Icons.home_work_outlined,
            title: 'No projects yet.',
            message: 'Your director adds you to a project.',
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.home_work_outlined), findsOneWidget);
    expect(find.text('No projects yet.'), findsOneWidget);
    expect(find.text('Your director adds you to a project.'), findsOneWidget);
  });
}
