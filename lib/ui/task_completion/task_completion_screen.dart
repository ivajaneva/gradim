import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../services/photo_picker.dart';
import '../core/app_card.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/photo_selection.dart';
import '../core/screen_header.dart';
import 'task_completion_view_model.dart';

class TaskCompletionScreen extends ConsumerWidget {
  const TaskCompletionScreen({
    super.key,
    required this.taskId,
    this.projectId,
    required this.onCompleted,
    required this.onReportDefect,
  });

  final String taskId;
  final String? projectId;
  final VoidCallback onCompleted;
  final ValueChanged<String> onReportDefect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = taskCompletionViewModelProvider(taskId);
    final state = ref.watch(provider);
    final result = state.asData?.value;
    final loaded = result is Success<TaskCompletionState> ? result.value : null;
    final wrongProject =
        loaded != null &&
        projectId != null &&
        loaded.detail.summary.projectId != projectId;
    final data = wrongProject ? null : loaded;
    final failure = result is Failed<TaskCompletionState>
        ? result.failure
        : wrongProject
        ? Failure.notFound
        : Failure.unknown;
    final user = ref.watch(currentUserIdProvider).value;

    return Scaffold(
      appBar: ScreenHeader(
        title: 'Complete task',
        subtitle: data?.detail.summary.title,
      ),
      body: SafeArea(
        child: switch (data) {
          _ when state.isLoading => const LoadingState(),
          null => ErrorState(
            failure: failure,
            onRetry: () => ref.invalidate(provider),
            message: failure == Failure.notFound ? 'Task not found.' : null,
          ),
          _ when data.isCompleted => const Center(
            child: Text('Task completed'),
          ),
          _ => PopScope(
            canPop: !data.isSubmitting,
            child: _CompletionForm(
              key: ValueKey((taskId, user)),
              data: data,
              vm: ref.read(provider.notifier),
              onCompleted: onCompleted,
              onComments: () => onReportDefect(taskId),
            ),
          ),
        },
      ),
    );
  }
}

class _CompletionForm extends ConsumerStatefulWidget {
  const _CompletionForm({
    super.key,
    required this.data,
    required this.vm,
    required this.onCompleted,
    required this.onComments,
  });

  final TaskCompletionState data;
  final TaskCompletionViewModel vm;
  final VoidCallback onCompleted;
  final VoidCallback onComments;

  @override
  ConsumerState<_CompletionForm> createState() => _CompletionFormState();
}

class _CompletionFormState extends ConsumerState<_CompletionForm> {
  bool _picking = false;

  Future<void> _pick() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final bytes = await selectPhoto(context, ref.read(photoPickerProvider));
      if (mounted && bytes != null) widget.vm.selectPhoto(bytes);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _complete() async {
    FocusScope.of(context).unfocus();
    final result = await widget.vm.complete();
    if (mounted && result is Success<void>) widget.onCompleted();
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final busy = data.isSubmitting || _picking;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Text('Photo of completed work (optional)', style: text.labelLarge),
        const SizedBox(height: 10),
        if (data.savedPhoto != null)
          const AppCard(
            child: Row(
              children: [
                Icon(Icons.check_circle_outline, color: AppColors.green),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Photo saved to this task. Retrying will not upload it again.',
                  ),
                ),
              ],
            ),
          )
        else if (data.selectedPhoto case final bytes?)
          ClipRRect(
            borderRadius: BorderRadius.circular(cardRadius),
            child: Stack(
              children: [
                AspectRatio(
                  aspectRatio: 1.6,
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.cover,
                    semanticLabel: 'Selected photo',
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('Preview unavailable')),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    tooltip: 'Remove photo',
                    onPressed: busy ? null : widget.vm.removeSelectedPhoto,
                    icon: const Icon(Icons.close),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 120,
            child: OutlinedButton.icon(
              onPressed: busy ? null : _pick,
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(_picking ? 'Preparing photo…' : 'Add photo'),
            ),
          ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: data.note,
          enabled: !busy,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Completion note (optional)',
            alignLabelWithHint: true,
          ),
          onChanged: widget.vm.setNote,
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Is the work done correctly?', style: text.titleMedium),
              const SizedBox(height: 4),
              Text(
                'If not, report a defect instead of completing the task.',
                style: text.bodySmall,
              ),
              if (data.failure case final failure?) ...[
                const SizedBox(height: 12),
                Text(switch (failure) {
                  Failure.noPermission =>
                    'You do not have permission to save this change.',
                  Failure.notAuthenticated => 'Please sign in again.',
                  _ when data.selectedPhoto != null =>
                    'Photo upload failed. Try again or remove the photo.',
                  _ => 'Could not complete the task. Tap Yes to retry.',
                }, style: const TextStyle(color: AppColors.red)),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.green,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 12,
                        ),
                      ),
                      onPressed: busy ? null : _complete,
                      icon: const Icon(Icons.check),
                      label: const Text('Yes'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: OutlinedButton(
                      onPressed: busy ? null : widget.onComments,
                      child: const Text(
                        'Have comments',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
              if (data.isSubmitting) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                const SizedBox(height: 6),
                Text(
                  data.selectedPhoto != null
                      ? 'Uploading photo…'
                      : 'Completing task…',
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
