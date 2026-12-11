import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/room_type.dart';
import 'room_types_view_model.dart';

/// Lists all room types from the database.
class RoomTypesScreen extends ConsumerWidget {
  const RoomTypesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(roomTypesViewModelProvider);
    final viewModel = ref.read(roomTypesViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Room types')),
      body: state.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => _Message(
          'Something went wrong.',
          onRetry: viewModel.reload,
        ),
        data: (result) => switch (result) {
          Success(:final value) => _RoomTypeList(value),
          Failed(:final failure) => _Message(
              _messageFor(failure),
              onRetry: viewModel.reload,
            ),
        },
      ),
    );
  }
}

/// Text shown to the user for each kind of failure.
String _messageFor(Failure failure) => switch (failure) {
      Failure.noConnection => 'No connection to the server.',
      Failure.noPermission => 'You do not have permission to see this.',
      _ => 'Something went wrong.',
};

class _RoomTypeList extends StatelessWidget {
  const _RoomTypeList(this.roomTypes);

  final List<RoomType> roomTypes;

  @override
  Widget build(BuildContext context) {
    if (roomTypes.isEmpty) {
      return const _Message('No room types yet.');
    }
    return ListView.separated(
      itemCount: roomTypes.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (_, index) {
        final roomType = roomTypes[index];
        return ListTile(
          title: Text(roomType.name),
          subtitle: roomType.isCommon ? const Text('Common area') : null,
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ],
        ),
      ),
    );
  }
}