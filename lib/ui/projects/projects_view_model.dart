import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/result/result.dart';
import '../../models/profile.dart';
import '../../models/project_summary.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/project_repository.dart';

/// What the Projects screen shows: who is signed in and their projects.
typedef ProjectsData = ({Profile profile, List<ProjectSummary> projects});

/// Gives the screen its view model.
final projectsViewModelProvider =
    AsyncNotifierProvider<ProjectsViewModel, Result<ProjectsData>>(
      ProjectsViewModel.new,
    );

/// State and actions of the Projects screen.
class ProjectsViewModel extends AsyncNotifier<Result<ProjectsData>> {
  @override
  Future<Result<ProjectsData>> build() async {
    final repository = ref.watch(projectRepositoryProvider);
    final profile = await ref.watch(currentProfileProvider.future);
    if (profile case Failed(:final failure)) return Failed(failure);

    final projects = await repository.fetchSummaries();
    if (projects case Failed(:final failure)) return Failed(failure);

    return Success((
      profile: (profile as Success<Profile>).value,
      projects: (projects as Success<List<ProjectSummary>>).value,
    ));
  }

  /// Loads everything again, after an error or on pull to refresh.
  Future<void> reload() async {
    if (ref.read(currentProfileProvider).value is Failed) {
      await ref.read(currentProfileProvider.notifier).reload();
    }
    if (!ref.mounted) return;
    ref.invalidateSelf();
    await future;
  }

  /// Signs out. The router then shows the sign-in screen.
  Future<void> signOut() => ref.read(authRepositoryProvider).signOut();
}
