import 'dart:async';

import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/contractor.dart';
import 'package:gradim/repositories/contractor_repository.dart';

class FakeContractorRepository implements ContractorRepository {
  Result<List<Contractor>> result = const Success([]);
  Result<Contractor> createResult = const Success(
    Contractor(id: 'new', name: 'Alex'),
  );
  final created = <(String, String?, String?)>[];
  Completer<void>? createGate;

  @override
  Future<Result<List<Contractor>>> fetchAll() async => result;

  @override
  Future<Result<Contractor>> create({
    required String name,
    String? phone,
    String? trade,
  }) async {
    created.add((name, phone, trade));
    await createGate?.future;
    return createResult;
  }
}
