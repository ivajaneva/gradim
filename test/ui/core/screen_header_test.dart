import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/ui/core/screen_header.dart';

Widget _screen({String? subtitle, List<Widget> actions = const []}) {
  return Scaffold(
    appBar: ScreenHeader(
      title: 'Plan of works',
      subtitle: subtitle,
      actions: actions,
    ),
    body: const SizedBox.shrink(),
  );
}

void main() {
  testWidgets('first screen: title and subtitle, no back button', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: _screen(subtitle: 'Liman 4'),
      ),
    );

    expect(find.text('Plan of works'), findsOneWidget);
    expect(find.text('Liman 4'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('opened screen: the back button goes back', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => _screen())),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Plan of works'), findsNothing);
  });

  testWidgets('shows the actions', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: _screen(
          actions: [
            IconButton(
              tooltip: 'Add',
              style: headerButtonStyle,
              icon: const Icon(Icons.add),
              onPressed: () => taps++,
            ),
          ],
        ),
      ),
    );

    await tester.tap(find.byTooltip('Add'));

    expect(taps, 1);
    expect(
      tester.getSize(find.byTooltip('Add')).height,
      greaterThanOrEqualTo(minTapSize),
    );
  });

  for (final scale in [1.3, 2.0, 3.0]) {
    testWidgets('large text ($scale×) from the phone settings fits', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: _screen(subtitle: 'Liman 4 · 140 tasks'),
          ),
        ),
      );

      // An overflow would be reported as an exception.
      expect(tester.takeException(), isNull);
      expect(find.text('Plan of works'), findsOneWidget);
    });
  }
}
