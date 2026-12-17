import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';

/// Color of the label text of the chip with [label].
Color? _labelColor(WidgetTester tester, String label) {
  final text = tester.widget<RichText>(
    find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(RawChip)),
      matching: find.byType(RichText),
    ),
  );
  return text.text.style?.color;
}

void main() {
  testWidgets('selected chips have white text on the dark background', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Column(
            children: [
              ChoiceChip(
                label: const Text('Choice on'),
                selected: true,
                onSelected: (_) {},
              ),
              FilterChip(
                label: const Text('Filter on'),
                selected: true,
                showCheckmark: false,
                onSelected: (_) {},
              ),
              ChoiceChip(
                label: const Text('Choice off'),
                selected: false,
                onSelected: (_) {},
              ),
              FilterChip(
                label: const Text('Filter off'),
                selected: false,
                onSelected: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(_labelColor(tester, 'Choice on'), Colors.white);
    expect(_labelColor(tester, 'Filter on'), Colors.white);
    expect(_labelColor(tester, 'Choice off'), AppColors.text);
    expect(_labelColor(tester, 'Filter off'), AppColors.text);
  });
}
