import 'dart:async';

import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/project_phase.dart';
import 'package:gradim/repositories/phase_repository.dart';

class FakePhaseRepository implements PhaseRepository {
  final projects = <String, Result<List<ProjectPhase>>>{};
  final updates = <(String, bool)>[];
  Result<void> updateResult = const Success(null);
  Completer<void>? updateGate;

  @override
  Future<Result<List<ProjectPhase>>> fetchForProject(String projectId) async =>
      projects[projectId] ?? const Success([]);

  @override
  Future<Result<void>> setActive(String projectPhaseId, bool isActive) async {
    updates.add((projectPhaseId, isActive));
    await updateGate?.future;
    return updateResult;
  }
}
