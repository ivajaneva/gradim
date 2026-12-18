import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_summary.dart';
import 'package:gradim/repositories/project_repository.dart';
import 'package:gradim/ui/project_overview/project_overview_screen.dart';

import '../../fakes/fake_project_repository.dart';

/// The screen with a fake repository. [summaries] are the results of
/// fetchSummary, one by one. The lists record the taps on the shortcuts.
Widget _screenWith(
  List<Result<ProjectSummary>> summaries, {
  List<String>? workPlans,
  List<String>? defects,
  List<String>? reports,
  List<String>? materials,
  List<String>? calendars,
}) {
  return ProviderScope(
    overrides: [
      projectRepositoryProvider.overrideWithValue(
        FakeProjectRepository(const [], summaries: summaries),
      ),
    ],
    child: MaterialApp(
      home: ProjectOverviewScreen(
        projectId: 'liman',
        onOpenWorkPlan: (name) => workPlans?.add(name),
        onReportDefect: (name) => reports?.add(name),
        onOpenDefects: (name) => defects?.add(name),
        onOpenMaterial: () => materials?.add('opened'),
        onOpenCalendar: () => calendars?.add('opened'),
      ),
    ),
  );
}

void main() {
  testWidgets('shows a spinner while loading', (tester) async {
    await tester.pumpWidget(_screenWith([Success(liman)]));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
  });

  testWidgets('shows the header, progress, counters and open defects', (
    tester,
  ) async {
    await tester.pumpWidget(_screenWith([Success(liman)]));
    await tester.pumpAndSettle();

    expect(find.text('Liman 4'), findsOneWidget);
    expect(find.text('Residential building · Novi Sad'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('1 / 4'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Not started'), findsOneWidget);
    expect(find.text('2 tasks late'), findsOneWidget);
    expect(find.text('OPEN'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('defects'), findsOneWidget);
  });

  testWidgets('shows "–" where there is no data yet', (tester) async {
    await tester.pumpWidget(_screenWith([Success(liman)]));
    await tester.pumpAndSettle();

    expect(find.text('Project finance'), findsOneWidget);
    expect(find.text('requests'), findsOneWidget);
    expect(find.text('appointments today'), findsOneWidget);
    // Three finance rows, requests and appointments today.
    expect(find.text('–'), findsNWidgets(5));
  });

  testWidgets('a project without an address shows only its type', (
    tester,
  ) async {
    final json = {
      'project_id': 'liman',
      'name': 'Liman 4',
      'type': 'residential_building',
      'address': null,
      'total_tasks': 0,
      'completed_tasks': 0,
      'in_progress_tasks': 0,
      'not_started_tasks': 0,
      'overdue_tasks': 0,
      'days_late': 0,
      'engineer_count': 0,
      'phases_in_progress': <String>[],
      'floor_count': 0,
      'apartment_count': 0,
      'open_defects': 0,
    };
    await tester.pumpWidget(
      _screenWith([Success(ProjectSummary.fromJson(json))]),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('null'), findsNothing);
  });

  testWidgets('a project without late tasks has no late badge', (tester) async {
    final onTime = ProjectSummary.fromJson(const {
      'project_id': 'liman',
      'name': 'Liman 4',
      'type': 'residential_building',
      'address': 'Novi Sad',
      'total_tasks': 4,
      'completed_tasks': 1,
      'in_progress_tasks': 2,
      'not_started_tasks': 1,
      'overdue_tasks': 0,
      'days_late': 0,
      'engineer_count': 1,
      'phases_in_progress': <String>[],
      'floor_count': 5,
      'apartment_count': 24,
      'open_defects': 0,
    });

    await tester.pumpWidget(_screenWith([Success(onTime)]));
    await tester.pumpAndSettle();

    expect(find.textContaining('late'), findsNothing);
  });

  testWidgets('a tap on the progress card opens the work plan', (tester) async {
    final workPlans = <String>[];
    await tester.pumpWidget(
      _screenWith([Success(liman)], workPlans: workPlans),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('25%'));

    expect(workPlans, ['Liman 4']);
  });

  testWidgets('Report defect opens the form, the defects tile the list', (
    tester,
  ) async {
    final defects = <String>[];
    final reports = <String>[];
    await tester.pumpWidget(
      _screenWith([Success(liman)], defects: defects, reports: reports),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report defect'));
    expect(reports, ['Liman 4']);
    expect(defects, isEmpty);
    // The OPEN row can be below the visible part of the list.
    await tester.ensureVisible(find.text('defects'));
    // The list moves only after the next frame.
    await tester.pumpAndSettle();
    await tester.tap(find.text('defects'));

    expect(defects, ['Liman 4']);
    expect(reports, hasLength(1));
  });

  testWidgets('the material shortcuts open the material', (tester) async {
    final materials = <String>[];
    await tester.pumpWidget(
      _screenWith([Success(liman)], materials: materials),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Request material'));
    await tester.tap(find.text('Material overview'));

    expect(materials, hasLength(2));
  });

  testWidgets('New appointment opens the calendar', (tester) async {
    final calendars = <String>[];
    await tester.pumpWidget(
      _screenWith([Success(liman)], calendars: calendars),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New appointment'));

    expect(calendars, ['opened']);
  });

  testWidgets('a project that is not there shows a message', (tester) async {
    await tester.pumpWidget(_screenWith([const Failed(Failure.notFound)]));
    await tester.pumpAndSettle();

    expect(find.text('Project not found.'), findsOneWidget);
    expect(find.text('25%'), findsNothing);
  });

  testWidgets('Retry loads the project again after an error', (tester) async {
    await tester.pumpWidget(
      _screenWith([const Failed(Failure.unknown), Success(liman)]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Something went wrong.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Liman 4'), findsOneWidget);
    expect(find.text('Something went wrong.'), findsNothing);
  });
}
