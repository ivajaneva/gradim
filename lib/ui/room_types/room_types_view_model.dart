import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/result.dart';
import '../../models/room_type.dart';
import '../../repositories/room_type_repository.dart';

/// Gives the screen its view model.
final roomTypesViewModelProvider =
    AsyncNotifierProvider<RoomTypesViewModel, Result<List<RoomType>>>(
  RoomTypesViewModel.new,
);

/// State and actions of the room types screen.
class RoomTypesViewModel extends AsyncNotifier<Result<List<RoomType>>> {
  /// Loads the list when the screen opens.
  @override
  Future<Result<List<RoomType>>> build() {
    return ref.watch(roomTypeRepositoryProvider).fetchAll();
  }

  /// Loads the list again, e.g. after a connection problem.
  Future<void> reload() async {
    state = const AsyncLoading();
    final result = await ref.read(roomTypeRepositoryProvider).fetchAll();
    if (!ref.mounted) return;
    state = AsyncData(result);
  }
}