import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/ui/core/progress_line.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(body: child),
);

double _filled(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(find.byType(FractionallySizedBox))
    .widthFactor!;

void main() {
  testWidgets('fills the bar and shows the percentage', (tester) async {
    await tester.pumpWidget(_wrap(const ProgressLine(value: 0.62)));

    expect(find.text('62%'), findsOneWidget);
    expect(_filled(tester), 0.62);
  });

  testWidgets('keeps values between 0 and 100 %', (tester) async {
    await tester.pumpWidget(_wrap(const ProgressLine(value: 1.4)));
    expect(find.text('100%'), findsOneWidget);
    expect(_filled(tester), 1);

    await tester.pumpWidget(_wrap(const ProgressLine(value: -0.2)));
    expect(find.text('0%'), findsOneWidget);
    expect(_filled(tester), 0);
  });

  testWidgets('can hide the percentage', (tester) async {
    await tester.pumpWidget(
      _wrap(const ProgressLine(value: 0.5, showPercent: false)),
    );

    expect(find.text('50%'), findsNothing);
    expect(_filled(tester), 0.5);
  });

  testWidgets('the screen reader reads the label and the percentage', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _wrap(
        const ProgressLine(value: 0.62, semanticsLabel: 'Project progress'),
      ),
    );

    expect(
      tester.getSemantics(find.byType(ProgressLine)),
      matchesSemantics(label: 'Project progress', value: '62%'),
    );
    semantics.dispose();
  });
}
