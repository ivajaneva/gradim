import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/repositories/defect_repository.dart';
import 'package:gradim/ui/core/status_badge.dart';
import 'package:gradim/ui/defects/defects_screen.dart';

import '../../fakes/fake_defect_repository.dart';

void main() {
  late FakeDefectRepository defects;

  setUp(() {
    defects = FakeDefectRepository();
    defects.lists['p'] = Success([
      testDefect(code: 'GR-031', note: 'Uneven tiles'),
      testDefect(
        id: 'd2',
        code: 'GR-029',
        note: 'Socket off axis',
        status: DefectStatus.inRepair,
        severity: DefectSeverity.critical,
        apartmentLabel: null,
        roomTypeName: 'Facade',
        contractorName: null,
        dueDate: DateUtils.dateOnly(DateTime.now())
            .subtract(const Duration(days: 8)),
        isOverdue: true,
      ),
      testDefect(id: 'd3', code: 'GR-001', status: DefectStatus.resolved),
    ]);
  });

  Future<void> pump(
    WidgetTester tester, {
    String? projectId = 'p',
    String? projectName,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [defectRepositoryProvider.overrideWithValue(defects)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: DefectsScreen(projectId: projectId, projectName: projectName),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the defects of the project with their details', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('Defects'), findsOneWidget);
    // The name comes from the data when the route has none.
    expect(find.text('Liman 4 · 2 active'), findsOneWidget);
    expect(find.text('GR-031 · Medium'), findsOneWidget);
    expect(find.text('Uneven tiles'), findsOneWidget);
    expect(find.text('Apt 12 · Bathroom'), findsWidgets);
    expect(find.text('Jovan Petrović'), findsWidgets);
    expect(find.text('2 h'), findsWidgets);
    expect(find.text('GR-029 · Critical'), findsOneWidget);
    expect(find.text('Facade'), findsOneWidget);
    expect(find.text('No contractor'), findsOneWidget);
    expect(find.text('Late 8 d'), findsOneWidget);
    expect(
      tester.widget<StatusBadge>(find.widgetWithText(StatusBadge, 'Open')).tone,
      BadgeTone.red,
    );
    expect(defects.fetchRequests, ['p']);
  });

  testWidgets('status chips filter the list and show counts', (tester) async {
    await pump(tester);

    expect(find.text('All 3'), findsOneWidget);
    expect(find.text('Open 1'), findsOneWidget);
    expect(find.text('Reported 0'), findsOneWidget);

    await tester.tap(find.text('In repair 1'));
    await tester.pumpAndSettle();
    expect(find.text('Socket off axis'), findsOneWidget);
    expect(find.text('Uneven tiles'), findsNothing);

    await tester.ensureVisible(find.text('Reported 0'));
    await tester.tap(find.text('Reported 0'));
    await tester.pumpAndSettle();
    expect(find.text('No defects with this status.'), findsOneWidget);

    await tester.ensureVisible(find.text('All 3'));
    await tester.tap(find.text('All 3'));
    await tester.pumpAndSettle();
    expect(find.text('Uneven tiles'), findsOneWidget);
  });

  testWidgets('the Defects tab shows all projects with the project name', (
    tester,
  ) async {
    defects.lists[null] = Success([
      testDefect(projectName: 'Zlatibor', apartmentLabel: null),
    ]);
    await pump(tester, projectId: null);

    expect(find.text('All projects · 1 active'), findsOneWidget);
    expect(find.text('Zlatibor · Bathroom'), findsOneWidget);
    expect(defects.fetchRequests, [null]);
  });

  testWidgets('an empty list says so', (tester) async {
    defects.lists['p'] = const Success([]);
    await pump(tester, projectName: 'Liman 4');

    expect(find.text('Liman 4 · 0 active'), findsOneWidget);
    expect(find.text('No defects.'), findsOneWidget);
  });

  testWidgets('an error can be retried, pull to refresh reloads', (
    tester,
  ) async {
    final saved = defects.lists['p']!;
    defects.lists['p'] = const Failed(Failure.noConnection);
    await pump(tester);
    expect(find.text('Retry'), findsOneWidget);

    defects.lists['p'] = saved;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Uneven tiles'), findsOneWidget);

    await tester.fling(find.text('Uneven tiles'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(defects.fetchRequests, ['p', 'p', 'p']);
  });

  test('defectAge is short', () {
    final now = DateTime(2026, 12, 18, 12);
    expect(defectAge(now.subtract(const Duration(minutes: 20)), now), 'now');
    expect(defectAge(now.subtract(const Duration(hours: 5)), now), '5 h');
    expect(defectAge(now.subtract(const Duration(days: 3)), now), '3 d');
  });

  test('days late count calendar days, also across a clock change', () {
    // Summer time starts in Europe on 29 March 2026.
    expect(daysLate(DateTime(2026, 3, 28), DateTime(2026, 3, 30, 0, 30)), 2);
    expect(daysLate(DateTime(2026, 3, 28), DateTime(2026, 3, 29, 23)), 1);
    // The server says late, the device is still on the due date.
    expect(daysLate(DateTime(2026, 3, 28), DateTime(2026, 3, 28, 23)), 1);
  });
}
