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
/// fetchSummary, one by one. [workPlans] and [defects] record the taps.
Widget _screenWith(
  List<Result<ProjectSummary>> summaries, {
  List<String>? workPlans,
  List<String>? defects,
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
        onOpenDefects: () => defects?.add('opened'),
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
    expect(find.text('Open defects'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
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

  testWidgets('the Work plan shortcut gives the project name', (tester) async {
    final workPlans = <String>[];
    await tester.pumpWidget(_screenWith([Success(liman)], workPlans: workPlans));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Work plan'));

    expect(workPlans, ['Liman 4']);
  });

  testWidgets('Report defect and the open defects tile open the defects', (
    tester,
  ) async {
    final defects = <String>[];
    await tester.pumpWidget(_screenWith([Success(liman)], defects: defects));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report defect'));
    await tester.tap(find.text('Open defects'));

    expect(defects, hasLength(2));
  });

  testWidgets('a project that is not there shows a message', (tester) async {
    await tester.pumpWidget(_screenWith([const Failed(Failure.notFound)]));
    await tester.pumpAndSettle();

    expect(find.text('Project not found.'), findsOneWidget);
    expect(find.text('Work plan'), findsNothing);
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
