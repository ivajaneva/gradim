import 'dart:async';

import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/new_task.dart';
import 'package:gradim/models/task_detail.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/task_repository.dart';

class FakeTaskRepository implements TaskRepository {
  final details = <String, Result<TaskDetail>>{};
  final updates = <(String, TaskStatus, String?)>[];
  Result<void> updateResult = const Success(null);
  Completer<void>? updateGate;
  final detailRequests = <String>[];
  Completer<void>? detailGate;

  @override
  Future<Result<TaskDetail>> fetchDetail(String taskId) async {
    detailRequests.add(taskId);
    final result =
        details[taskId] ?? const Failed<TaskDetail>(Failure.notFound);
    await detailGate?.future;
    return result;
  }

  @override
  Future<Result<void>> updateStatus(String taskId, TaskStatus status) async {
    updates.add((taskId, status, null));
    await updateGate?.future;
    return updateResult;
  }

  @override
  Future<Result<void>> complete(String taskId, {String? note}) async {
    updates.add((taskId, TaskStatus.completed, note));
    await updateGate?.future;
    return updateResult;
  }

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
