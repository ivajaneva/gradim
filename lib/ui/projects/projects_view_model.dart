import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/result/result.dart';
import '../../models/profile.dart';
import '../../repositories/auth_repository.dart';

/// Gives the screen its view model.
final projectsViewModelProvider =
    AsyncNotifierProvider<ProjectsViewModel, Result<Profile>>(
  ProjectsViewModel.new,
);

/// State and actions of the (temporary) Projects screen: the signed-in
/// user's profile and sign-out. The project list comes in #9.
class ProjectsViewModel extends AsyncNotifier<Result<Profile>> {
  @override
  Future<Result<Profile>> build() => ref.watch(currentProfileProvider.future);

  /// Loads the profile again, e.g. after a connection problem.
  Future<void> reload() =>
      ref.read(currentProfileProvider.notifier).reload();

  /// Signs out. The router then shows the sign-in screen.
  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();
}
