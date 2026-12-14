import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../app/session.dart';
import '../core/result/result.dart';
import '../models/room_type.dart';

/// Gives the same RoomTypeRepository to everyone who asks for it.
/// Rebuilt when the user changes, so nothing of the previous user remains.
final roomTypeRepositoryProvider = Provider<RoomTypeRepository>((ref) {
  ref.watch(currentUserIdProvider);
  return RoomTypeRepository(Supabase.instance.client);
});

/// The only place that reads room types from the database.
class RoomTypeRepository {
  const RoomTypeRepository(this._client);

  final SupabaseClient _client;

  /// All room types, sorted by name.
  Future<Result<List<RoomType>>> fetchAll() {
    return guard(() async {
      final rows = await _client
          .from('room_type')
          .select('id, name, is_common')
          .order('name');
      return rows.map(RoomType.fromJson).toList();
    });
  }
}
