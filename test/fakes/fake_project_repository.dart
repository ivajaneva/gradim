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
});

/// Returns the given results one by one instead of calling the database.
class FakeProjectRepository implements ProjectRepository {
  FakeProjectRepository(this._results);

  final List<Result<List<ProjectSummary>>> _results;

  @override
  Future<Result<List<ProjectSummary>>> fetchSummaries() async =>
      _results.length > 1 ? _results.removeAt(0) : _results.first;
}
