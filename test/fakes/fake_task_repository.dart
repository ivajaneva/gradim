import 'dart:async';

import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/new_task.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/task_repository.dart';

class FakeTaskRepository implements TaskRepository {
  final projects = <String, Result<List<TaskSummary>>>{};
  final created = <NewTask>[];
  Result<String> createResult = const Success('task-1');
  Completer<void>? createGate;

  @override
  Future<Result<String>> create(NewTask task) async {
    created.add(task);
    await createGate?.future;
    return createResult;
  }

  @override
  Future<Result<List<TaskSummary>>> fetchForProject(String projectId) async =>
      projects[projectId] ?? const Success([]);
}
