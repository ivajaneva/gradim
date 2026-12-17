import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/task_repository.dart';

class FakeTaskRepository implements TaskRepository {
  final projects = <String, Result<List<TaskSummary>>>{};

  @override
  Future<Result<List<TaskSummary>>> fetchForProject(String projectId) async =>
      projects[projectId] ?? const Success([]);
}
