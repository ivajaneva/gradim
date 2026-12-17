import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/room_type.dart';
import '../core/app_card.dart';
import '../core/empty_state.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/screen_header.dart';
import 'room_types_view_model.dart';

/// Lists all room types from the database.
class RoomTypesScreen extends ConsumerWidget {
  const RoomTypesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(roomTypesViewModelProvider);
    final viewModel = ref.read(roomTypesViewModelProvider.notifier);

    return Scaffold(
      appBar: const ScreenHeader(title: 'Room types'),
      body: state.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(failure: Failure.unknown, onRetry: viewModel.reload),
        data: (result) => switch (result) {
          Success(:final value) => _RoomTypeList(value),
          Failed(:final failure) => ErrorState(
            failure: failure,
            onRetry: viewModel.reload,
          ),
        },
      ),
    );
  }
}

class _RoomTypeList extends StatelessWidget {
  const _RoomTypeList(this.roomTypes);

  final List<RoomType> roomTypes;

  @override
  Widget build(BuildContext context) {
    if (roomTypes.isEmpty) {
      return const EmptyState(title: 'No room types yet.');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final (index, roomType) in roomTypes.indexed) ...[
                if (index > 0) const Divider(indent: 16, endIndent: 16),
                ListTile(
                  title: Text(roomType.name),
                  subtitle: roomType.isCommon
                      ? const Text('Common area')
                      : null,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
