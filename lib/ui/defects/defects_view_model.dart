import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../../repositories/defect_repository.dart';

/// Gives the screen its view model. The argument is the project, or null for
/// the defects of all projects (the Defects tab).
final defectsViewModelProvider = AsyncNotifierProvider.autoDispose
    .family<DefectsViewModel, Result<List<DefectSummary>>, String?>(
      DefectsViewModel.new,
    );

/// State and actions of the defect list (screen 12).
class DefectsViewModel extends AsyncNotifier<Result<List<DefectSummary>>> {
  DefectsViewModel(this._projectId);

  final String? _projectId;

  @override
  Future<Result<List<DefectSummary>>> build() =>
      ref.watch(defectRepositoryProvider).fetchAll(projectId: _projectId);

  /// Loads the list again, after an error or on pull to refresh.
  Future<void> reload() async {
    ref.invalidateSelf();
    await future;
  }
}
