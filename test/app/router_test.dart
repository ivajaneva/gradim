import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/app_shell.dart';
import 'package:gradim/app/gradim_app.dart';
import 'package:gradim/app/router.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/models/project_summary.dart';
import 'package:gradim/models/room_type.dart';
import 'package:gradim/models/task_detail.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/building_repository.dart';
import 'package:gradim/repositories/contractor_repository.dart';
import 'package:gradim/repositories/defect_repository.dart';
import 'package:gradim/repositories/phase_repository.dart';
import 'package:gradim/repositories/photo_repository.dart';
import 'package:gradim/repositories/project_repository.dart';
import 'package:gradim/repositories/room_type_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/ui/coming_soon/coming_soon_screen.dart';
import 'package:gradim/ui/defect_details/defect_details_screen.dart';
import 'package:gradim/ui/defects/defects_screen.dart';
import 'package:gradim/ui/login/login_screen.dart';
import 'package:gradim/ui/new_defect/new_defect_screen.dart';
import 'package:gradim/ui/new_task/new_task_screen.dart';
import 'package:gradim/ui/project_overview/project_overview_screen.dart';
import 'package:gradim/ui/projects/projects_screen.dart';
import 'package:gradim/ui/task_completion/task_completion_screen.dart';
import 'package:gradim/ui/task_details/task_details_screen.dart';
import 'package:gradim/ui/work_plan/work_plan_screen.dart';
import 'package:gradim/ui/work_plan/work_plan_view_model.dart';

import '../fakes/fake_auth_repository.dart';
import '../fakes/fake_building_repository.dart';
import '../fakes/fake_contractor_repository.dart';
import '../fakes/fake_defect_repository.dart';
import '../fakes/fake_phase_repository.dart';
import '../fakes/fake_photo_repository.dart';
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
  FakeProjectRepository? projects,
  FakeDefectRepository? defects,
}) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      roomTypeRepositoryProvider.overrideWithValue(_FakeRoomTypeRepository()),
      projectRepositoryProvider.overrideWithValue(
        projects ??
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
      photoRepositoryProvider.overrideWithValue(FakePhotoRepository()),
      buildingRepositoryProvider.overrideWithValue(FakeBuildingRepository()),
      contractorRepositoryProvider.overrideWithValue(
        FakeContractorRepository(),
      ),
      defectRepositoryProvider.overrideWithValue(
        defects ?? FakeDefectRepository(),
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
  group('task navigation', () {
    const project = 'liman';
    const task = 'task-b';
    const title = 'Entire building – Excavation';
    late FakeTaskRepository tasks;
    late FakePhaseRepository phases;
    late FakeDefectRepository defects;

    void setStatus(TaskStatus status) {
      final summary = TaskSummary(
        taskId: task,
        projectId: project,
        projectPhaseId: 'phase-a',
        phaseName: 'Foundations',
        scope: TaskScope.building,
        activity: 'Excavation',
        status: status,
        title: title,
        isOverdue: false,
        apartmentLabels: const [],
      );
      tasks.projects[project] = Success([summary]);
      tasks.details[task] = Success(
        TaskDetail(summary: summary, createdAt: DateTime.utc(2026)),
      );
    }

    setUp(() {
      tasks = FakeTaskRepository();
      phases = FakePhaseRepository();
      phases.projects[project] = const Success([
        ProjectPhase(
          id: 'phase-a',
          projectId: project,
          phaseId: 'catalogue-a',
          name: 'Foundations',
          sortOrder: 1,
          isActive: true,
        ),
      ]);
      setStatus(TaskStatus.notStarted);
      defects = FakeDefectRepository();
    });

    Future<void> open(
      WidgetTester tester,
      String path, {
      FakeProjectRepository? projects,
    }) async {
      await tester.pumpWidget(
        _appWith(
          FakeAuthRepository(signedInAs: 'director-id'),
          phases: phases,
          tasks: tasks,
          projects: projects,
          defects: defects,
        ),
      );
      await tester.pumpAndSettle();
      _container(tester).read(routerProvider).go(path, extra: 'Liman 4');
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    testWidgets(
      '04 → 06 → 07 refreshes status, phase count and the original project',
      (tester) async {
        final summaries = <Result<List<ProjectSummary>>>[
          Success([liman]),
        ];
        await open(
          tester,
          AppRoutes.workPlan(project),
          projects: FakeProjectRepository(summaries),
        );
        expect(find.text('0/1'), findsOneWidget);
        await tap(tester, title);
        final screen = tester.widget<TaskDetailsScreen>(
          find.byType(TaskDetailsScreen),
        );
        expect((screen.projectId, screen.taskId), (project, task));
        expect(find.byType(NavigationBar), findsOneWidget);
        await _openTab(tester, 'Calendar');
        await _openTab(tester, 'Projects');
        expect(find.byType(TaskDetailsScreen), findsOneWidget);
        setStatus(TaskStatus.inProgress);
        await tap(tester, 'Start');
        expect(find.text('In progress'), findsOneWidget);
        // Offstage tabs can pause Riverpod listeners until the page is visible.
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(WorkPlanScreen), findsOneWidget);
        final plan =
            _container(tester)
                    .read(workPlanViewModelProvider(project))
                    .requireValue
                as Success<WorkPlanState>;
        expect(
          plan.value.activePhases.single.tasks.single.status,
          TaskStatus.inProgress,
        );
        await tap(tester, title);
        await tap(tester, 'Mark complete');
        final form = tester.widget<TaskCompletionScreen>(
          find.byType(TaskCompletionScreen),
        );
        expect((form.projectId, form.taskId), (project, task));
        expect(find.byType(NavigationBar), findsNothing);
        summaries[0] = Success([
          ProjectSummary.fromJson(const {
            'project_id': project,
            'name': 'Liman 4',
            'type': 'residential_building',
            'total_tasks': 4,
            'completed_tasks': 2,
            'in_progress_tasks': 2,
            'not_started_tasks': 0,
            'overdue_tasks': 0,
            'days_late': 0,
            'engineer_count': 1,
            'phases_in_progress': ['Tiling'],
            'floor_count': 5,
            'apartment_count': 24,
            'open_defects': 0,
          }),
        ]);
        setStatus(TaskStatus.completed);
        await tap(tester, 'Yes');
        expect(find.byType(TaskDetailsScreen), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        expect(find.text('Mark complete'), findsNothing);
        expect(tasks.updates, [
          (task, TaskStatus.inProgress, null),
          (task, TaskStatus.completed, null),
        ]);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('1/1'), findsOneWidget);
        expect(
          tester
              .widget<WorkPlanScreen>(find.byType(WorkPlanScreen))
              .projectName,
          'Liman 4',
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('50%'), findsOneWidget);
      },
    );

    testWidgets(
      'defect actions open the defect form for the task, without the tabs',
      (tester) async {
        await open(tester, AppRoutes.taskDetails(project, task));
        await tap(tester, 'Report defect');
        var form = tester.widget<NewDefectScreen>(find.byType(NewDefectScreen));
        expect((form.projectId, form.taskId), (project, task));
        expect(form.projectName, 'Liman 4');
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.text(title), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(TaskDetailsScreen), findsOneWidget);

        await tap(tester, 'Mark complete');
        await tap(tester, 'Have comments');
        form = tester.widget<NewDefectScreen>(find.byType(NewDefectScreen));
        expect((form.projectId, form.taskId), (project, task));
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(TaskCompletionScreen), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Not started'), findsOneWidget);
        expect(tasks.updates, isEmpty);
        expect(defects.reports, isEmpty);
      },
    );

    testWidgets('a saved defect refreshes the Defects tab', (tester) async {
      await open(tester, AppRoutes.defects);
      expect(find.byType(DefectsScreen), findsOneWidget);
      expect(defects.fetchRequests, [null]);

      await open(tester, AppRoutes.taskDetails(project, task));
      await tap(tester, 'Report defect');
      await tester.enterText(find.byType(TextFormField), 'Cracked tile');
      await tap(tester, 'Save defect');

      expect(find.byType(NewDefectScreen), findsNothing);
      expect(find.byType(TaskDetailsScreen), findsOneWidget);
      expect(defects.reports.single.$1.taskId, task);
      defects.lists[null] = Success([testDefect(note: 'Cracked tile')]);
      await _openTab(tester, 'Defects');
      expect(find.text('Cracked tile'), findsOneWidget);
    });

    testWidgets('the task shows its open defects, which open their details', (
      tester,
    ) async {
      final defect = testDefect(projectId: project, note: 'Cracked tile');
      defects.taskLists[task] = Success([
        defect,
        testDefect(id: 'done', status: DefectStatus.resolved),
      ]);
      defects.details[defect.id] = Success(testDetail(summary: defect));

      await open(tester, AppRoutes.taskDetails(project, task));
      expect(find.text('1 open defect'), findsOneWidget);
      await tap(tester, 'Cracked tile');

      final screen = tester.widget<DefectDetailsScreen>(
        find.byType(DefectDetailsScreen),
      );
      expect((screen.defectId, screen.projectId), (defect.id, project));
      expect(find.byType(NavigationBar), findsOneWidget);

      defects.taskLists[task] = const Success([]);
      defects.details[defect.id] = Success(
        testDetail(
          summary: testDefect(
            projectId: project,
            status: DefectStatus.reported,
          ),
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Mark reported'),
        200,
        scrollable: find
            .descendant(
              of: find.byType(DefectDetailsScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(tester, 'Mark reported');
      expect(defects.statusChanges.single.$3, DefectStatus.reported);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(TaskDetailsScreen), findsOneWidget);
    });

    testWidgets(
      'a direct completion link stays open on failure and returns after retry',
      (tester) async {
        await open(tester, AppRoutes.taskCompletion(project, task));
        tasks.updateResult = const Failed(Failure.noConnection);
        await tap(tester, 'Yes');
        expect(find.byType(TaskCompletionScreen), findsOneWidget);
        expect(find.textContaining('Tap Yes to retry'), findsOneWidget);
        tasks.updateResult = const Success(null);
        setStatus(TaskStatus.completed);
        await tap(tester, 'Yes');
        expect(find.byType(TaskDetailsScreen), findsOneWidget);
        expect(find.text('Completed'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('1/1'), findsOneWidget);
      },
    );

    testWidgets('direct completion link rejects a mismatched project', (
      tester,
    ) async {
      await open(tester, AppRoutes.taskCompletion('other', task));
      expect(find.text('Task not found.'), findsOneWidget);
      expect(find.text('Yes'), findsNothing);
      expect(find.text(title), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(TaskDetailsScreen), findsOneWidget);
      expect(find.text('Task not found.'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
    });
  });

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

  testWidgets('the project overview opens the defect form and the list', (
    tester,
  ) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liman 4'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Report defect'));
    await tester.pumpAndSettle();
    final form = tester.widget<NewDefectScreen>(find.byType(NewDefectScreen));
    expect(
      (form.projectId, form.taskId, form.projectName),
      ('liman', null, 'Liman 4'),
    );
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('defects'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(ProjectOverviewScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('defects'));
    await tester.pumpAndSettle();
    final list = tester.widget<DefectsScreen>(find.byType(DefectsScreen));
    expect((list.projectId, list.projectName), ('liman', 'Liman 4'));
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.pageBack();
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
    expect(
      find.byType(ProjectOverviewScreen, skipOffstage: false),
      findsNothing,
    );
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

      for (final label in ['Calendar', 'Material', 'Contractors']) {
        await _openTab(tester, label);

        final screen = tester.widget<ComingSoonScreen>(
          find.byType(ComingSoonScreen),
        );
        expect(screen.title, label);
        expect(find.text('Coming soon'), findsOneWidget);
      }
    });

    testWidgets('the Defects tab lists the defects of all projects', (
      tester,
    ) async {
      final defects = FakeDefectRepository();
      defects.lists[null] = Success([testDefect(projectName: 'Zlatibor')]);
      await tester.pumpWidget(
        _appWith(
          FakeAuthRepository(signedInAs: 'director-id'),
          defects: defects,
        ),
      );
      await tester.pumpAndSettle();

      await _openTab(tester, 'Defects');

      final screen = tester.widget<DefectsScreen>(find.byType(DefectsScreen));
      expect(screen.projectId, isNull);
      expect(find.text('All projects · 1 active'), findsOneWidget);
      expect(find.byType(BackButton), findsNothing);
    });

    testWidgets('a defect in the Defects tab opens its details there', (
      tester,
    ) async {
      final defects = FakeDefectRepository();
      final defect = testDefect(note: 'Cracked tile');
      defects.lists[null] = Success([defect]);
      defects.details[defect.id] = Success(testDetail(summary: defect));
      await tester.pumpWidget(
        _appWith(
          FakeAuthRepository(signedInAs: 'director-id'),
          defects: defects,
        ),
      );
      await tester.pumpAndSettle();
      await _openTab(tester, 'Defects');

      await tester.tap(find.text('Cracked tile'));
      await tester.pumpAndSettle();

      final screen = tester.widget<DefectDetailsScreen>(
        find.byType(DefectDetailsScreen),
      );
      expect((screen.defectId, screen.projectId), (defect.id, null));
      expect(find.text('GR-001'), findsOneWidget);
      await _openTab(tester, 'Projects');
      await _openTab(tester, 'Defects');
      expect(find.byType(DefectDetailsScreen), findsOneWidget);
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

  testWidgets('project defects stay in the Projects tab', (tester) async {
    final defects = FakeDefectRepository();
    defects.lists['project-a'] = Success([testDefect()]);
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id'), defects: defects),
    );
    await tester.pumpAndSettle();

    _container(tester)
        .read(routerProvider)
        .go(AppRoutes.projectDefects('project-a'));
    await tester.pumpAndSettle();

    final screen = tester.widget<DefectsScreen>(find.byType(DefectsScreen));
    expect(screen.projectId, 'project-a');
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Liman 4 · 1 active'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ProjectsScreen), findsOneWidget);
  });

  test('the defect form path carries the task', () {
    expect(AppRoutes.newDefect('p'), '/projects/p/defects/new');
    expect(
      AppRoutes.newDefect('p', taskId: 't'),
      '/projects/p/defects/new?task=t',
    );
  });

  test('defect details stay in the tab they were opened from', () {
    expect(AppRoutes.defectDetails('d'), '/defects/d');
    expect(
      AppRoutes.defectDetails('d', projectId: 'p'),
      '/projects/p/defects/d',
    );
  });
}
