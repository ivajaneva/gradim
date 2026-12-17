import 'dart:async';
import 'dart:typed_data';

import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/photo.dart';
import 'package:gradim/repositories/photo_repository.dart';

class FakePhotoRepository implements PhotoRepository {
  final photos = <String, Result<List<Photo>>>{};
  final urls = <String, Result<String>>{};
  final uploads = <(String, String, Uint8List)>[];
  final requests = <String>[];
  Result<Photo> uploadResult = const Failed(Failure.unknown);
  Completer<void>? uploadGate;
  Completer<void>? urlGate;

  @override
  Future<Result<List<Photo>>> fetchForTask(String taskId) async {
    requests.add(taskId);
    return photos[taskId] ?? const Success([]);
  }

  @override
  Future<Result<String>> createSignedUrl(String storagePath) async {
    await urlGate?.future;
    return urls[storagePath] ?? Success('signed/$storagePath');
  }

  @override
  Future<Result<Photo>> uploadTaskPhoto(
    String projectId,
    String taskId,
    Uint8List bytes,
  ) async {
    uploads.add((projectId, taskId, bytes));
    await uploadGate?.future;
    return uploadResult;
  }
}
