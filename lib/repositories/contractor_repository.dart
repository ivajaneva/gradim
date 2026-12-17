import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/contractor.dart';

final contractorRepositoryProvider = Provider<ContractorRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return ContractorRepository(Supabase.instance.client);
});

class ContractorRepository {
  const ContractorRepository(this._client);

  final SupabaseClient _client;
  static const _pageSize = 1000;

  static const _columns = 'id, name, phone, trade';

  Future<Result<List<Contractor>>> fetchAll() {
    return guard(() async {
      final contractors = <Contractor>[];
      while (true) {
        final rows = await _client
            .from('contractor')
            .select(_columns)
            .order('name', ascending: true)
            .order('id', ascending: true)
            .range(contractors.length, contractors.length + _pageSize - 1);
        contractors.addAll(rows.map(Contractor.fromJson));
        if (rows.length < _pageSize) return contractors;
      }
    });
  }

  Future<Result<Contractor>> create({
    required String name,
    String? phone,
    String? trade,
  }) {
    return guard(() async {
      final row = await _client
          .from('contractor')
          .insert({'name': name, 'phone': phone, 'trade': trade})
          .select(_columns)
          .single();
      return Contractor.fromJson(row);
    });
  }
}
