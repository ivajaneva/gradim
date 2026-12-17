import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/ui/core/app_card.dart';

Widget _wrap(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('shows its content on a white card', (tester) async {
    await tester.pumpWidget(_wrap(const AppCard(child: Text('Liman 4'))));

    expect(find.text('Liman 4'), findsOneWidget);
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(AppCard),
        matching: find.byType(Material),
      ),
    );
    expect(material.color, AppColors.surface);
  });

  testWidgets('can be tapped when onTap is set', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(AppCard(onTap: () => taps++, child: const Text('Liman 4'))),
    );

    await tester.tap(find.text('Liman 4'));

    expect(taps, 1);
  });

  testWidgets('only a tappable card is a button for the screen reader', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      _wrap(AppCard(onTap: () {}, child: const Text('A'))),
    );
    expect(
      tester.getSemantics(find.byType(AppCard)),
      isSemantics(label: 'A', isButton: true, hasTapAction: true),
    );

    await tester.pumpWidget(_wrap(const AppCard(child: Text('B'))));
    expect(
      tester.getSemantics(find.byType(AppCard)),
      isSemantics(label: 'B', isButton: false, hasTapAction: false),
    );
    semantics.dispose();
  });
}
