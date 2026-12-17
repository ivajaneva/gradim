import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/result/failure.dart';
import '../core/result/result.dart';
import '../models/profile.dart';
import '../ui/login/login_screen.dart';
import '../ui/new_task/new_task_screen.dart';
import '../ui/projects/projects_screen.dart';
import '../ui/room_types/room_types_screen.dart';
import '../ui/work_plan/work_plan_screen.dart';
import 'session.dart';

/// Paths of all screens, so they are written in one place only.
class AppRoutes {
  const AppRoutes._();

  static const login = '/login';
  static const projects = '/projects';
  static const roomTypes = '/projects/room-types';

  static String workPlan(String projectId) => '/projects/$projectId/work-plan';
  static String newTask(String projectId) => '${workPlan(projectId)}/new-task';
}

/// All screens of the app and their paths.
///
/// Not signed in: only the sign-in screen. Signed in: the sign-in screen
/// is left as soon as the profile is loaded. A redirect replaces the whole
/// navigation stack, so Back after a sign-out shows no data.
final routerProvider = Provider<GoRouter>((ref) {
  // Tells the router to run redirect again; the router itself is created
  // only once, so the navigation state is kept.
  final refresh = ValueNotifier(0);
  ref.listen(currentUserIdProvider, (_, _) => refresh.value++);
  ref.listen(currentProfileProvider, (_, _) => refresh.value++);

  final router = GoRouter(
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
      GoRoute(
        path: AppRoutes.projects,
        builder: (context, state) => const ProjectsScreen(),
        routes: [
          GoRoute(
            path: 'room-types',
            builder: (context, state) => const RoomTypesScreen(),
          ),
          GoRoute(
            path: ':id/work-plan',
            builder: (context, state) => WorkPlanScreen(
              projectId: state.pathParameters['id']!,
              projectName: state.extra is String ? state.extra as String : null,
              onAddTask: () => context.push<bool>(
                AppRoutes.newTask(state.pathParameters['id']!),
                extra: state.extra,
              ),
            ),
            routes: [
              GoRoute(
                path: 'new-task',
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
  );

  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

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
