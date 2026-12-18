import 'dart:async';
import 'dart:typed_data';

import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/models/new_defect.dart';
import 'package:gradim/repositories/defect_repository.dart';

class FakeDefectRepository implements DefectRepository {
  /// Lists by project; the key null is the Defects tab (all projects).
  final lists = <String?, Result<List<DefectSummary>>>{};
  final fetchRequests = <String?>[];
  Completer<void>? fetchGate;

  /// Apartment ids by task.
  final coverage = <String, Result<Set<String>>>{};
  final coverageRequests = <String>[];
  Completer<void>? coverageGate;

  final reports = <(NewDefect, Uint8List?)>[];
  Result<String> reportResult = const Success('defect-1');
  Completer<void>? reportGate;

  /// Lists by task, for the task details card.
  final taskLists = <String, Result<List<DefectSummary>>>{};

  @override
  Future<Result<List<DefectSummary>>> fetchAll({
    String? projectId,
    String? taskId,
  }) async {
    if (taskId != null) return taskLists[taskId] ?? const Success([]);
    fetchRequests.add(projectId);
    await fetchGate?.future;
    return lists[projectId] ?? const Success([]);
  }

  final details = <String, Result<DefectDetail>>{};
  final detailRequests = <String>[];

  @override
  Future<Result<DefectDetail>> fetchDetail(String defectId) async {
    detailRequests.add(defectId);
    return details[defectId] ?? const Failed(Failure.notFound);
  }

  final statusChanges = <(String, DefectStatus, DefectStatus, String?)>[];
  Result<void> statusResult = const Success(null);
  Completer<void>? statusGate;

  @override
  Future<Result<void>> changeStatus(
    String defectId, {
    required DefectStatus from,
    required DefectStatus to,
    String? note,
  }) async {
    statusChanges.add((defectId, from, to, note));
    await statusGate?.future;
    return statusResult;
  }

  final entries = <(String, String, String?, Uint8List?, String)>[];
  Result<void> entryResult = const Success(null);

  @override
  Future<Result<void>> addEntry(
    String projectId,
    String defectId, {
    String? note,
    Uint8List? photo,
    required String entryId,
  }) async {
    entries.add((projectId, defectId, note, photo, entryId));
    return entryResult;
  }

  @override
  Future<Result<Set<String>>> fetchTaskApartmentIds(String taskId) async {
    coverageRequests.add(taskId);
    await coverageGate?.future;
    return coverage[taskId] ?? const Success({});
  }

  @override
  Future<Result<String>> report(NewDefect defect, {Uint8List? photo}) async {
    reports.add((defect, photo));
    await reportGate?.future;
    return reportResult;
  }
}

/// A defect for tests; change only what the test needs.
DefectSummary testDefect({
  String id = 'defect-1',
  String code = 'GR-001',
  String projectId = 'project-a',
  String projectName = 'Liman 4',
  String? note = 'Cracked tile',
  String? apartmentLabel = '12',
  String? roomTypeName = 'Bathroom',
  String? contractorName = 'Jovan Petrović',
  String? contractorPhone,
  DefectSeverity severity = DefectSeverity.medium,
  DefectStatus status = DefectStatus.open,
  DateTime? dueDate,
  bool isOverdue = false,
  DateTime? createdAt,
  String? imageUrl,
}) => DefectSummary(
  id: id,
  code: code,
  projectId: projectId,
  projectName: projectName,
  taskId: 'task-1',
  taskActivity: 'Tiling',
  apartmentLabel: apartmentLabel,
  roomTypeName: roomTypeName,
  contractorName: contractorName,
  contractorPhone: contractorPhone,
  contractorTrade: contractorName == null ? null : 'Tiler',
  severity: severity,
  status: status,
  note: note,
  dueDate: dueDate,
  isOverdue: isOverdue,
  createdAt: createdAt ?? DateTime.now().subtract(const Duration(hours: 2)),
  imageUrl: imageUrl,
);

/// Defect details for tests: the defect, one photo and its first entry.
DefectDetail testDetail({DefectSummary? summary, List<DefectEvent>? events}) =>
    DefectDetail(
      summary: summary ?? testDefect(contractorPhone: '064 222 3344'),
      photoUrls: const ['https://gradim.test/photo.jpg'],
      events:
          events ??
          [
            DefectEvent(
              id: 'e1',
              newStatus: DefectStatus.open,
              entry: 'Defect reported.',
              authorName: 'Ana Stanković',
              createdAt: DateTime(2026, 12, 7, 15, 58),
            ),
          ],
    );
