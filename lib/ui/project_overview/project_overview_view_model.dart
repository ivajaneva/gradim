import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../../models/project_summary.dart';
import '../../repositories/project_repository.dart';

/// Gives the screen its view model, one for each project.
final projectOverviewViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<ProjectOverviewViewModel, Result<ProjectSummary>, String>(
      ProjectOverviewViewModel.new,
    );

/// State and actions of the project overview screen.
class ProjectOverviewViewModel extends AsyncNotifier<Result<ProjectSummary>> {
  ProjectOverviewViewModel(this._projectId);

  final String _projectId;

  @override
  Future<Result<ProjectSummary>> build() {
    return ref.watch(projectRepositoryProvider).fetchSummary(_projectId);
  }

  /// Loads the project again, after an error or on pull to refresh.
  Future<void> reload() async {
    ref.invalidateSelf();
    await future;
  }
}