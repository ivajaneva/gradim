import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/result/failure.dart';
import '../core/result/result.dart';
import '../models/profile.dart';
import '../ui/coming_soon/coming_soon_screen.dart';
import '../ui/login/login_screen.dart';
import '../ui/new_task/new_task_screen.dart';
import '../ui/project_overview/project_overview_screen.dart';
import '../ui/projects/projects_screen.dart';
import '../ui/projects/projects_view_model.dart';
import '../ui/room_types/room_types_screen.dart';
import '../ui/task_completion/task_completion_screen.dart';
import '../ui/task_details/task_details_screen.dart';
import '../ui/task_details/task_details_view_model.dart';
import '../ui/work_plan/work_plan_screen.dart';
import '../ui/work_plan/work_plan_view_model.dart';
import 'app_shell.dart';
import 'session.dart';

/// Paths of all screens, so they are written in one place only.
class AppRoutes {
  const AppRoutes._();

  static const login = '/login';

  // First screen of each tab.
  static const projects = '/projects';
  static const calendar = '/calendar';
  static const defects = '/defects';
  static const material = '/material';
  static const contractors = '/contractors';

  static const roomTypes = '/projects/room-types';
  static const newProject = '/projects/new';

  static String project(String projectId) => '/projects/$projectId';
  static String workPlan(String projectId) => '/projects/$projectId/work-plan';
  static String newTask(String projectId) => '${workPlan(projectId)}/new-task';
  static String taskDetails(String projectId, String taskId) =>
      '${workPlan(projectId)}/tasks/$taskId';
  static String taskCompletion(String projectId, String taskId) =>
      '${taskDetails(projectId, taskId)}/complete';
}

/// All screens of the app and their paths.
///
/// Not signed in: only the sign-in screen. Signed in: the sign-in screen
/// is left as soon as the profile is loaded. A redirect replaces the whole
/// navigation stack, so Back after a sign-out shows no data.
///
/// Screens of a signed-in user are in the tabs of the bottom navigation
/// ([AppShell]). Each tab keeps its own stack while another tab is open.
final routerProvider = Provider<GoRouter>((ref) {
  // Tells the router to run redirect again; the router itself is created
  // only once, so the navigation state is kept.
  final refresh = ValueNotifier(0);
  ref.listen(currentUserIdProvider, (_, _) => refresh.value++);
  ref.listen(currentProfileProvider, (_, _) => refresh.value++);

  // Navigator above the bottom navigation. A route with
  // `parentNavigatorKey: rootNavigatorKey` covers the whole screen, without
  // the tabs (forms such as a new task).
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  void refreshProgress(String projectId) {
    ref.invalidate(workPlanViewModelProvider(projectId));
    ref.invalidate(projectsViewModelProvider);
    // #21: refresh the project overview here once available.
  }

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutes.projects,
    refreshListenable: refresh,
    redirect: (context, state) {
      final signedIn = ref.read(currentUserIdProvider).value != null;
      final atLogin = state.matchedLocation == AppRoutes.login;
      if (!signedIn) return atLogin ? null : AppRoutes.login;
      if (atLogin && _profileSettled(ref.read(currentProfileProvider))) {
        return AppRoutes.projects;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => AppRoutes.projects),
      GoRoute(
        path: AppRoutes.login,
        builder: (context, state) => const LoginScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell),
        // One branch per tab, in the order of AppTab.
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.projects,
                builder: (context, state) => const ProjectsScreen(),
                routes: [
                  GoRoute(
                    path: 'room-types',
                    builder: (context, state) => const RoomTypesScreen(),
                  ),
                  // Creating a project is not in the prototype. Before ':id',
                  // so that 'new' is not taken for a project id.
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const ComingSoonScreen(
                      title: 'New project',
                      icon: Icons.add_business_outlined,
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return ProjectOverviewScreen(
                        projectId: id,
                        onOpenWorkPlan: (name) =>
                            context.push(AppRoutes.workPlan(id), extra: name),
                        // Reporting and listing defects come in #25.
                        onOpenDefects: () => context.go(AppRoutes.defects),
                        // Material and appointments are not in the prototype.
                        onOpenMaterial: () => context.go(AppRoutes.material),
                        onOpenCalendar: () => context.go(AppRoutes.calendar),
                      );
                    },
                  ),
                  GoRoute(
                    path: ':id/work-plan',
                    builder: (context, state) => WorkPlanScreen(
                      projectId: state.pathParameters['id']!,
                      projectName: state.extra is String
                          ? state.extra as String
                          : null,
                      onAddTask: () => context.push<bool>(
                        AppRoutes.newTask(state.pathParameters['id']!),
                        extra: state.extra,
                      ),
                      onOpenTask: (taskId) => context.push<bool>(
                        AppRoutes.taskDetails(
                          state.pathParameters['id']!,
                          taskId,
                        ),
                        extra: state.extra,
                      ),
                    ),
                    routes: [
                      GoRoute(
                        path: 'tasks/:taskId',
                        builder: (context, state) {
                          final projectId = state.pathParameters['id']!;
                          final taskId = state.pathParameters['taskId']!;
                          return TaskDetailsScreen(
                            projectId: projectId,
                            taskId: taskId,
                            onStarted: () => refreshProgress(projectId),
                            onMarkComplete: () async {
                              final completed = await context.push<bool>(
                                AppRoutes.taskCompletion(projectId, taskId),
                                extra: state.extra,
                              );
                              // A cancelled form may have saved a photo before a failed update.
                              if (context.mounted && completed != true) {
                                ref.invalidate(
                                  taskDetailsViewModelProvider(taskId),
                                );
                              }
                            },
                            onReportDefect: () =>
                                _reportDefect(context, projectId, taskId),
                          );
                        },
                        routes: [
                          GoRoute(
                            path: 'complete',
                            parentNavigatorKey: rootNavigatorKey,
                            builder: (context, state) {
                              final projectId = state.pathParameters['id']!;
                              final taskId = state.pathParameters['taskId']!;
                              return TaskCompletionScreen(
                                taskId: taskId,
                                projectId: projectId,
                                onCompleted: () {
                                  ref.invalidate(
                                    taskDetailsViewModelProvider(taskId),
                                  );
                                  refreshProgress(projectId);
                                  context.pop(true);
                                },
                                onReportDefect: (id) =>
                                    _reportDefect(context, projectId, id),
                              );
                            },
                          ),
                        ],
                      ),
                      // A form covers the whole screen, without the tabs.
                      GoRoute(
                        path: 'new-task',
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => NewTaskScreen(
                          projectId: state.pathParameters['id']!,
                          projectName: state.extra is String
                              ? state.extra as String
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          _comingSoonBranch(AppRoutes.calendar, AppTab.calendar),
          _comingSoonBranch(AppRoutes.defects, AppTab.defects),
          _comingSoonBranch(AppRoutes.material, AppTab.material),
          _comingSoonBranch(AppRoutes.contractors, AppTab.contractors),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

// #25: open the defect form for projectId with taskId preselected.
void _reportDefect(BuildContext context, String projectId, String taskId) {
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Defect reporting is not available yet.')),
  );
}

/// A tab whose screens are not built yet.
StatefulShellBranch _comingSoonBranch(String path, AppTab tab) {
  return StatefulShellBranch(
    routes: [
      GoRoute(
        path: path,
        builder: (context, state) =>
            ComingSoonScreen(title: tab.label, icon: tab.icon),
      ),
    ],
  );
}

/// True when the profile is loaded, or failed for a reason the Projects
/// screen can retry. An account without a profile stays on the sign-in
/// screen until it is signed out (see GradimApp).
bool _profileSettled(AsyncValue<Result<Profile>> profile) {
  if (profile.isLoading) return false;
  return switch (profile.value) {
    Failed(failure: Failure.notFound) => false,
    _ => true,
  };
}
