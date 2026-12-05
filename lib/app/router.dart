import 'package:go_router/go_router.dart';

import '../ui/home/home_screen.dart';
import '../ui/room_types/room_types_screen.dart';

/// Paths of all screens, so they are written in one place only.
class AppRoutes {
  const AppRoutes._();

  static const home = '/';
  static const roomTypes = '/room-types';
}

/// All screens of the app and their paths.
final router = GoRouter(
  routes: [
    GoRoute(
      path: AppRoutes.home,
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: AppRoutes.roomTypes,
      builder: (context, state) => const RoomTypesScreen(),
    ),
  ],
);