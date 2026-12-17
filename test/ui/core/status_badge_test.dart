import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/ui/core/status_badge.dart';

void main() {
  testWidgets('shows the label in the colors of its tone', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: Column(
            children: [
              StatusBadge('Late 4 d', tone: BadgeTone.red),
              StatusBadge('On schedule', tone: BadgeTone.green),
            ],
          ),
        ),
      ),
    );

    final late = tester.widget<Text>(find.text('Late 4 d'));
    expect(late.style?.color, BadgeTone.red.foreground);
    final onSchedule = tester.widget<Text>(find.text('On schedule'));
    expect(onSchedule.style?.color, BadgeTone.green.foreground);

    final box = tester.widget<DecoratedBox>(
      find.ancestor(
        of: find.text('Late 4 d'),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect((box.decoration as BoxDecoration).color, BadgeTone.red.background);
  });

  testWidgets('every tone is readable (WCAG AA contrast)', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Column(
            children: [
              for (final tone in BadgeTone.values)
                StatusBadge('Badge ${tone.name}', tone: tone),
            ],
          ),
        ),
      ),
    );

    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
