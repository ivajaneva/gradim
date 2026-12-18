import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_summary.dart';
import 'package:gradim/repositories/project_repository.dart';

final liman = ProjectSummary.fromJson(const {
  'project_id': 'liman',
  'name': 'Liman 4',
  'type': 'residential_building',
  'address': 'Novi Sad',
  'total_tasks': 4,
  'completed_tasks': 1,
  'in_progress_tasks': 2,
  'not_started_tasks': 1,
  'overdue_tasks': 2,
  'days_late': 3,
  'engineer_count': 1,
  'phases_in_progress': ['Tiling'],
  'floor_count': 5,
  'apartment_count': 24,
  'open_defects': 12,
});

/// Returns the given results one by one instead of calling the database.
/// [summaries] are the results of fetchSummary. Without them it is notFound.
class FakeProjectRepository implements ProjectRepository {
  FakeProjectRepository(
    this._results, {
    List<Result<ProjectSummary>> summaries = const [],
  }) : _summaries = [...summaries];

  final List<Result<List<ProjectSummary>>> _results;
  final List<Result<ProjectSummary>> _summaries;

  @override
  Future<Result<List<ProjectSummary>>> fetchSummaries() async =>
      _results.length > 1 ? _results.removeAt(0) : _results.first;

  @override
  Future<Result<ProjectSummary>> fetchSummary(String projectId) async {
    if (_summaries.isEmpty) return const Failed(Failure.notFound);
    return _summaries.length > 1 ? _summaries.removeAt(0) : _summaries.first;
  }
}
