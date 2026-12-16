import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/apartment.dart';
import '../models/building_floor.dart';

final buildingRepositoryProvider = Provider<BuildingRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return BuildingRepository(Supabase.instance.client);
});

class BuildingRepository {
  const BuildingRepository(this._client);

  final SupabaseClient _client;
  static const _pageSize = 1000;

  Future<Result<List<BuildingFloor>>> fetchFloors(String projectId) {
    return guard(() async {
      final floors = <BuildingFloor>[];
      while (true) {
        final rows = await _client
            .from('floor')
            .select('id, project_id, label, sort_order')
            .eq('project_id', projectId)
            .order('sort_order', ascending: true)
            .order('id', ascending: true)
            .range(floors.length, floors.length + _pageSize - 1);
        floors.addAll(rows.map(BuildingFloor.fromJson));
        if (rows.length < _pageSize) return floors;
      }
    });
  }

  Future<Result<List<Apartment>>> fetchApartments(String projectId) {
    return guard(() async {
      final apartments =
          <({Apartment item, int floor, BigInt? number, int position})>[];
      final digits = RegExp(r'^[0-9]+$');
      while (true) {
        final rows = await _client
            .from('apartment')
            .select('id, floor_id, label, floor!inner(sort_order)')
            .eq('floor.project_id', projectId)
            .order('label', ascending: true)
            .order('id', ascending: true)
            .range(apartments.length, apartments.length + _pageSize - 1);
        for (final row in rows) {
          final item = Apartment.fromJson(row);
          apartments.add((
            item: item,
            floor: row['floor']['sort_order'] as int,
            number: digits.hasMatch(item.label)
                ? BigInt.parse(item.label)
                : null,
            position: apartments.length,
          ));
        }
        if (rows.length < _pageSize) break;
      }

      // Match task_overview across pages. Server order breaks ties using
      // PostgreSQL's label collation and the apartment UUID.
      apartments.sort((a, b) {
        final floor = a.floor.compareTo(b.floor);
        if (floor != 0) return floor;
        if (a.number == null && b.number != null) return 1;
        if (a.number != null && b.number == null) return -1;
        final number = a.number?.compareTo(b.number!) ?? 0;
        return number != 0 ? number : a.position.compareTo(b.position);
      });
      return apartments.map((entry) => entry.item).toList();
    });
  }
}
