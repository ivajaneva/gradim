import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/profile.dart';
import 'package:gradim/models/project_summary.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/project_repository.dart';
import 'package:gradim/ui/projects/projects_screen.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_project_repository.dart';

/// The screen with fake repositories instead of the real ones.
Widget _screenWith(
  List<Result<List<ProjectSummary>>> results, {
  FakeAuthRepository? auth,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(
        auth ?? FakeAuthRepository(signedInAs: 'director-id'),
      ),
      projectRepositoryProvider.overrideWithValue(
        FakeProjectRepository(results),
      ),
    ],
    child: const MaterialApp(home: ProjectsScreen()),
  );
}

void main() {
  testWidgets('shows a spinner while loading', (tester) async {
    await tester.pumpWidget(_screenWith([const Success([])]));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pumpAndSettle();
  });

  testWidgets('a project without late tasks is on track', (tester) async {
    final onTime = ProjectSummary.fromJson(const {
      'project_id': 'house',
      'name': 'Zlatibor',
      'type': 'house',
      'address': null,
      'total_tasks': 2,
      'completed_tasks': 1,
      'in_progress_tasks': 1,
      'not_started_tasks': 0,
      'overdue_tasks': 0,
      'days_late': 0,
      'engineer_count': 1,
      'phases_in_progress': <String>[],
      'floor_count': 0,
      'apartment_count': 0,
      'open_defects': 0,
    });

    await tester.pumpWidget(
      _screenWith([
        Success([onTime]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('On track'), findsOneWidget);
    expect(find.textContaining('Late'), findsNothing);
  });

  testWidgets('shows the greeting and a project card', (tester) async {
    await tester.pumpWidget(
      _screenWith([
        Success([liman]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('Hello, Marko Jović'), findsOneWidget);
    expect(find.text('Liman 4'), findsOneWidget);
    expect(find.text('5 floors · 24 apartments'), findsOneWidget);
    expect(find.text('Late 3 d'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('Phase: Tiling'), findsOneWidget);
    expect(find.text('1 engineer'), findsOneWidget);
  });

  testWidgets('the header shows the statistics', (tester) async {
    await tester.pumpWidget(
      _screenWith([
        Success([liman]),
      ]),
    );
    await tester.pumpAndSettle();

    // One project with 12 open defects; there is no data for requests.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('projects'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('open defects'), findsOneWidget);
    expect(find.text('–'), findsOneWidget);
    expect(find.text('requests'), findsOneWidget);
  });

  testWidgets('a director sees the New project button', (tester) async {
    await tester.pumpWidget(
      _screenWith([
        Success([liman]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('New project'), findsOneWidget);
  });

  testWidgets('an engineer does not see the New project button', (
    tester,
  ) async {
    final engineer = FakeAuthRepository(
      signedInAs: 'engineer-id',
      profileResult: const Success(
        Profile(
          id: 'engineer-id',
          fullName: 'Ana Horvat',
          role: UserRole.engineer,
          companyId: 'company-id',
        ),
      ),
    );
    await tester.pumpWidget(
      _screenWith([
        Success([liman]),
      ], auth: engineer),
    );
    await tester.pumpAndSettle();

    expect(find.text('Liman 4'), findsOneWidget);
    expect(find.text('New project'), findsNothing);
  });

  testWidgets('shows a message when there are no projects', (tester) async {
    await tester.pumpWidget(_screenWith([const Success([])]));
    await tester.pumpAndSettle();

    expect(find.text('No projects yet.'), findsOneWidget);
  });

  testWidgets('retry loads the list after a connection error', (tester) async {
    await tester.pumpWidget(
      _screenWith([
        const Failed(Failure.noConnection),
        Success([liman]),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('No connection to the server.'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Liman 4'), findsOneWidget);
  });
}
