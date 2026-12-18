import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/app_shell.dart';
import 'package:gradim/app/gradim_app.dart';
import 'package:gradim/app/router.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/models/room_type.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/building_repository.dart';
import 'package:gradim/repositories/contractor_repository.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:gradim/repositories/project_repository.dart';
import 'package:gradim/repositories/room_type_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/ui/coming_soon/coming_soon_screen.dart';
import 'package:gradim/ui/login/login_screen.dart';
import 'package:gradim/ui/new_task/new_task_screen.dart';
import 'package:gradim/ui/project_overview/project_overview_screen.dart';
import 'package:gradim/ui/projects/projects_screen.dart';
import 'package:gradim/ui/work_plan/work_plan_screen.dart';

import '../fakes/fake_auth_repository.dart';
import '../fakes/fake_building_repository.dart';
import '../fakes/fake_contractor_repository.dart';
import '../fakes/fake_phase_repository.dart';
import '../fakes/fake_project_repository.dart';
import '../fakes/fake_task_repository.dart';

class _FakeRoomTypeRepository implements RoomTypeRepository {
  @override
  Future<Result<List<RoomType>>> fetchAll() async =>
      const Success([RoomType(id: '1', name: 'Kitchen', isCommon: false)]);
}

/// The whole app with fake repositories.
Widget _appWith(
  FakeAuthRepository auth, {
  FakePhaseRepository? phases,
  FakeTaskRepository? tasks,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      roomTypeRepositoryProvider.overrideWithValue(_FakeRoomTypeRepository()),
      projectRepositoryProvider.overrideWithValue(
        FakeProjectRepository(
          [
            Success([liman]),
          ],
          summaries: [Success(liman)],
        ),
      ),
      phaseRepositoryProvider.overrideWithValue(
        phases ?? FakePhaseRepository(),
      ),
      taskRepositoryProvider.overrideWithValue(tasks ?? FakeTaskRepository()),
      buildingRepositoryProvider.overrideWithValue(FakeBuildingRepository()),
      contractorRepositoryProvider.overrideWithValue(
        FakeContractorRepository(),
      ),
    ],
    child: const GradimApp(),
  );
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'marko@gradim.test');
  await tester.enterText(find.byType(TextFormField).at(1), 'secret');
  await tester.tap(find.text('Sign in'));
  await tester.pumpAndSettle();
}

/// A tab of the bottom navigation.
Finder _tab(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(_tab(label));
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) {
  return ProviderScope.containerOf(
    tester.element(find.byType(GradimApp)),
    listen: false,
  );
}

void main() {
  testWidgets('not signed in: the sign-in screen is shown', (tester) async {
    await tester.pumpWidget(_appWith(FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ProjectsScreen), findsNothing);
  });

  testWidgets('sign-in opens Projects with the user\'s name', (tester) async {
    await tester.pumpWidget(_appWith(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await _signIn(tester);

    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(find.text('Hello, Marko Jović'), findsOneWidget);
    expect(find.text('Liman 4'), findsOneWidget);
  });

  testWidgets('a tap on a project card opens the project', (tester) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Liman 4'));
    await tester.pumpAndSettle();

    expect(find.byType(ProjectOverviewScreen), findsOneWidget);
  });

  testWidgets('the New project button opens Coming soon', (tester) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('New project'));
    await tester.pumpAndSettle();

    final screen = tester.widget<ComingSoonScreen>(
      find.byType(ComingSoonScreen),
    );
    expect(screen.title, 'New project');
    expect(find.text('Coming soon'), findsOneWidget);
  });

  testWidgets('a saved session opens Projects right away', (tester) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('after sign-out no screen with data is left', (tester) async {
    final auth = FakeAuthRepository(signedInAs: 'director-id');
    await tester.pumpWidget(_appWith(auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Liman 4'));
    await tester.pumpAndSettle();
    expect(find.byType(ProjectOverviewScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ProjectsScreen, skipOffstage: false), findsNothing);
    expect(find.byType(ProjectOverviewScreen, skipOffstage: false), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('an account without a profile is signed out with a message', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      profileResult: const Failed(Failure.notFound),
    );
    await tester.pumpWidget(_appWith(auth));
    await tester.pumpAndSettle();

    await _signIn(tester);

    expect(auth.signOutCalls, 1);
    expect(find.byType(ProjectsScreen, skipOffstage: false), findsNothing);
    expect(
      find.text('This account is not set up. Contact your director.'),
      findsOneWidget,
    );
  });

  testWidgets('a saved session without a profile is signed out on start', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      signedInAs: 'someone-id',
      profileResult: const Failed(Failure.notFound),
    );
    await tester.pumpWidget(_appWith(auth));
    await tester.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('This account is not set up. Contact your director.'),
      findsOneWidget,
    );
  });

  group('bottom navigation', () {
    testWidgets('a signed-in user sees five tabs, the sign-in screen none', (
      tester,
    ) async {
      await tester.pumpWidget(_appWith(FakeAuthRepository()));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);

      await _signIn(tester);

      expect(find.byType(NavigationDestination), findsNWidgets(5));
      for (final tab in AppTab.values) {
        expect(_tab(tab.label), findsOneWidget);
      }
    });

    testWidgets('tabs without screens show Coming soon', (tester) async {
      await tester.pumpWidget(
        _appWith(FakeAuthRepository(signedInAs: 'director-id')),
      );
      await tester.pumpAndSettle();

      for (final label in ['Calendar', 'Defects', 'Material', 'Contractors']) {
        await _openTab(tester, label);

        final screen = tester.widget<ComingSoonScreen>(
          find.byType(ComingSoonScreen),
        );
        expect(screen.title, label);
        expect(find.text('Coming soon'), findsOneWidget);
      }
    });

    testWidgets('each tab remembers where the user was', (tester) async {
      await tester.pumpWidget(
        _appWith(FakeAuthRepository(signedInAs: 'director-id')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Liman 4'));
      await tester.pumpAndSettle();
      expect(find.byType(ProjectOverviewScreen), findsOneWidget);

      await _openTab(tester, 'Calendar');
      expect(find.byType(ProjectOverviewScreen), findsNothing);

      await _openTab(tester, 'Projects');
      expect(find.byType(ProjectOverviewScreen), findsOneWidget);
    });

    testWidgets('tapping the open tab goes back to its first screen', (
      tester,
    ) async {
      await tester.pumpWidget(
        _appWith(FakeAuthRepository(signedInAs: 'director-id')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Liman 4'));
      await tester.pumpAndSettle();
      await _openTab(tester, 'Projects');

      expect(find.byType(ProjectOverviewScreen), findsNothing);
      expect(find.byType(ProjectsScreen), findsOneWidget);
    });

    testWidgets('sign-out from another tab leaves no tab behind', (
      tester,
    ) async {
      final auth = FakeAuthRepository(signedInAs: 'director-id');
      await tester.pumpWidget(_appWith(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Liman 4'));
      await tester.pumpAndSettle();
      await _openTab(tester, 'Calendar');
      await _openTab(tester, 'Projects');
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(ComingSoonScreen, skipOffstage: false), findsNothing);
      expect(
        find.byType(ProjectOverviewScreen, skipOffstage: false),
        findsNothing,
      );

      await _signIn(tester);

      expect(find.byType(ProjectsScreen), findsOneWidget);
      expect(find.byType(ProjectOverviewScreen), findsNothing);
    });

    testWidgets('buttons and tabs are at least 48 dp', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(_appWith(FakeAuthRepository()));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      await _signIn(tester);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      await tester.tap(find.text('Liman 4'));
      await tester.pumpAndSettle();
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      semantics.dispose();
    });
  });

  testWidgets('work plan route opens the correct project', (tester) async {
    const projectId = 'project-a';

    final phases = FakePhaseRepository();

    phases.projects[projectId] = const Success([
      ProjectPhase(
        id: 'phase-a',
        projectId: projectId,
        phaseId: 'catalogue-a',
        name: 'Foundations',
        sortOrder: 1,
        isActive: true,
      ),
    ]);

    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id'), phases: phases),
    );
    await tester.pumpAndSettle();

    final router = _container(tester).read(routerProvider);

    router.go(AppRoutes.workPlan(projectId));
    await tester.pumpAndSettle();

    expect(find.byType(WorkPlanScreen), findsOneWidget);

    final screen = tester.widget<WorkPlanScreen>(find.byType(WorkPlanScreen));

    expect(screen.projectId, projectId);
    expect(find.text('Foundations'), findsOneWidget);
    expect(find.text('0/0'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(find.byType(WorkPlanScreen), findsNothing);
  });

  testWidgets('work plan route passes the optional project name', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    final router = _container(tester).read(routerProvider);

    router.go(AppRoutes.workPlan('project-a'), extra: 'Test project');
    await tester.pumpAndSettle();

    final screen = tester.widget<WorkPlanScreen>(find.byType(WorkPlanScreen));

    expect(screen.projectId, 'project-a');
    expect(screen.projectName, 'Test project');
    expect(find.text('Test project · 0 tasks'), findsOneWidget);
  });

  testWidgets('work plan route works without a project name', (tester) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    final router = _container(tester).read(routerProvider);

    router.go(AppRoutes.workPlan('project-b'));
    await tester.pumpAndSettle();

    final screen = tester.widget<WorkPlanScreen>(find.byType(WorkPlanScreen));

    expect(screen.projectId, 'project-b');
    expect(screen.projectName, isNull);
    expect(find.text('0 tasks'), findsOneWidget);
    expect(find.text('No active phases.'), findsOneWidget);
  });

  testWidgets('an unauthenticated user cannot open the work plan route', (
    tester,
  ) async {
    await tester.pumpWidget(_appWith(FakeAuthRepository()));
    await tester.pumpAndSettle();

    final router = _container(tester).read(routerProvider);

    router.go(AppRoutes.workPlan('project-a'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(WorkPlanScreen, skipOffstage: false), findsNothing);
    expect(find.byType(ProjectsScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('work plan is in the Projects tab, new task covers the tabs', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    final router = _container(tester).read(routerProvider);

    router.go(AppRoutes.workPlan('project-a'));
    await tester.pumpAndSettle();

    expect(find.byType(WorkPlanScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();

    expect(find.byType(NewTaskScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byType(WorkPlanScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
