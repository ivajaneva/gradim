import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/session.dart';
import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/task_summary.dart';
import '../../services/photo_picker.dart';
import '../core/app_card.dart';
import '../core/error_state.dart';
import '../core/format_price.dart';
import '../core/loading_state.dart';
import '../core/photo_selection.dart';
import '../core/screen_header.dart';
import '../core/status_badge.dart';
import '../defects/task_defects_card.dart';
import 'task_details_view_model.dart';

class TaskDetailsScreen extends ConsumerStatefulWidget {
  const TaskDetailsScreen({
    super.key,
    required this.taskId,
    this.projectId,
    this.onStarted,
    this.onMarkComplete,
    this.onReportDefect,
    this.onOpenDefect,
  });

  final String taskId;
  final String? projectId;
  final VoidCallback? onStarted;
  final VoidCallback? onMarkComplete;
  final VoidCallback? onReportDefect;

  /// Opens the details of an open defect of this task (#25).
  final ValueChanged<String>? onOpenDefect;

  @override
  ConsumerState<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends ConsumerState<TaskDetailsScreen> {
  bool _picking = false;

  Future<void> _addPhoto() async {
    final id = widget.taskId;
    final user = ref.read(currentUserIdProvider).value;
    setState(() => _picking = true);
    try {
      final bytes = await selectPhoto(context, ref.read(photoPickerProvider));
      if (!mounted ||
          bytes == null ||
          widget.taskId != id ||
          ref.read(currentUserIdProvider).value != user) {
        return;
      }
      await ref
          .read(taskDetailsViewModelProvider(id).notifier)
          .uploadPhoto(bytes);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = taskDetailsViewModelProvider(widget.taskId);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final result = state.asData?.value;
    final loaded = result is Success<TaskDetailsState> ? result.value : null;
    final wrongProject =
        loaded != null &&
        widget.projectId != null &&
        loaded.detail.summary.projectId != widget.projectId;
    final data = wrongProject ? null : loaded;
    final task = data?.detail.summary;
    // Keep the location and activity on separate lines in the compact header.
    final suffix = ' – ${task?.activity}';
    final splitTitle = task != null && task.title.endsWith(suffix);
    final failure = result is Failed<TaskDetailsState>
        ? result.failure
        : wrongProject
        ? Failure.notFound
        : Failure.unknown;
    return Scaffold(
      appBar: ScreenHeader(
        title: splitTitle
            ? task.title.substring(0, task.title.length - suffix.length)
            : task?.title ?? 'Task details',
        subtitle: splitTitle
            ? [task.activity, ?task.phaseName].join(' · ')
            : task?.phaseName,
      ),
      body: state.isLoading
          ? const LoadingState()
          : data == null || task == null
          ? ErrorState(
              failure: failure,
              onRetry: vm.reload,
              message: failure == Failure.notFound ? 'Task not found.' : null,
            )
          : PopScope(
              canPop: !data.isBusy,
              child: SafeArea(child: _content(data, task, vm)),
            ),
    );
  }

  Widget _content(
    TaskDetailsState data,
    TaskSummary task,
    TaskDetailsViewModel vm,
  ) {
    final busy = data.isBusy || _picking;
    final text = Theme.of(context).textTheme;
    final detail = data.detail;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _Assignment(task),
        TaskDefectsCard(taskId: task.taskId, onOpen: widget.onOpenDefect),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Agreed price', style: text.bodySmall),
              Text(
                task.agreedPrice == null
                    ? 'Not specified'
                    : '${formatPrice(task.agreedPrice!)} RSD',
                style: text.headlineSmall,
              ),
            ],
          ),
        ),
        if (task.isCompleted) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Completion', style: text.titleMedium),
                Text(
                  detail.completedAt == null
                      ? 'Completion date unknown'
                      : 'Completed on ${_date(detail.completedAt!.toLocal())}',
                ),
                if (detail.completionNote case final note?) Text(note),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'PHOTOS (${data.photos.length})',
          style: text.labelLarge?.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in data.photos)
              if (item.url case Success(:final value))
                _PhotoTile(value, onRetry: busy ? null : vm.reload)
              else
                _PhotoError(onRetry: busy ? null : vm.reload),
            SizedBox.square(
              dimension: 80,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: busy ? null : _addPhoto,
                child: _picking || data.isUploading
                    ? const LoadingState()
                    : const Tooltip(
                        message: 'Add photo',
                        child: Icon(Icons.add, size: 30),
                      ),
              ),
            ),
          ],
        ),
        if (data.photoFailure != null) ...[
          const Text('Could not refresh photos.'),
          TextButton(
            onPressed: busy ? null : vm.reload,
            child: const Text('Retry'),
          ),
        ],
        if (data.operationFailure != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              data.operationFailure == Failure.noPermission
                  ? 'You cannot change this task.'
                  : 'Could not save your change. Try again.',
              style: const TextStyle(color: AppColors.red),
            ),
          ),
        const SizedBox(height: 20),
        if (task.status == TaskStatus.notStarted) ...[
          FilledButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final started = await vm.startTask();
                    if (mounted && started is Success<void>) {
                      widget.onStarted?.call();
                    }
                  },
            icon: const Icon(Icons.play_arrow),
            label: Text(data.isStarting ? 'Starting…' : 'Start'),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red,
                side: const BorderSide(color: AppColors.red),
              ),
              onPressed: busy ? null : widget.onReportDefect,
              icon: const Icon(Icons.warning_amber_rounded),
              label: const Text('Report defect'),
            ),
            if (!task.isCompleted)
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                onPressed: busy ? null : widget.onMarkComplete,
                icon: const Icon(Icons.check),
                label: const Text('Mark complete'),
              ),
          ],
        ),
      ],
    );
  }
}

String _date(DateTime date) => '${date.day}.${date.month}.${date.year}';

class _Assignment extends StatelessWidget {
  const _Assignment(this.task);
  final TaskSummary task;

  Future<void> _call(BuildContext context, String phone) async {
    final number = phone.replaceAll(RegExp(r'[\s().-]'), '');
    try {
      if (RegExp(r'^\+?\d+$').hasMatch(number) &&
          await launchUrl(Uri(scheme: 'tel', path: number))) {
        return;
      }
    } catch (_) {
      // A dialer is not available on every device.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the phone app.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = task.contractorPhone?.trim();
    final text = Theme.of(context).textTheme;
    final name = task.contractorName;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 6,
            children: [
              switch (task.status) {
                TaskStatus.notStarted => const StatusBadge(
                  'Not started',
                  tone: BadgeTone.gray,
                ),
                TaskStatus.inProgress => const StatusBadge(
                  'In progress',
                  tone: BadgeTone.orange,
                ),
                TaskStatus.completed => const StatusBadge(
                  'Completed',
                  tone: BadgeTone.green,
                ),
              },
              Text(
                task.dueDate == null
                    ? 'No due date'
                    : 'Due: ${_date(task.dueDate!)}',
                style: text.bodyMedium?.copyWith(
                  color: task.isOverdue ? AppColors.red : AppColors.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              CircleAvatar(
                child: name == null || name.trim().isEmpty
                    ? const Icon(Icons.person_outline)
                    : Text(
                        name
                            .trim()
                            .split(RegExp(r'\s+'))
                            .take(2)
                            .map((part) => part.characters.first)
                            .join()
                            .toUpperCase(),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name ?? 'No contractor assigned',
                      style: text.titleMedium,
                    ),
                    if (task.contractorTrade case final trade?)
                      Text(trade, style: text.bodySmall),
                    if (phone != null && phone.isNotEmpty) Text(phone),
                  ],
                ),
              ),
              if (phone != null && phone.isNotEmpty)
                IconButton(
                  tooltip: 'Call contractor',
                  onPressed: () => _call(context, phone),
                  icon: const Icon(
                    Icons.phone_outlined,
                    color: AppColors.green,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PhotoError extends StatelessWidget {
  const _PhotoError({required this.onRetry});
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 80,
    child: IconButton.filledTonal(
      tooltip: 'Retry photo',
      onPressed: onRetry,
      icon: const Icon(Icons.broken_image_outlined),
    ),
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile(this.url, {required this.onRetry});
  final String url;
  final VoidCallback? onRetry;

  Widget _image({bool preview = false}) => Image.network(
    url,
    fit: preview ? BoxFit.contain : BoxFit.cover,
    cacheWidth: preview ? null : 320,
    frameBuilder: (context, child, frame, sync) =>
        frame == null ? const LoadingState() : child,
    errorBuilder: (context, error, stack) => preview
        ? const Center(child: Text('Could not load photo.'))
        : _PhotoError(onRetry: onRetry),
  );

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(controlRadius),
    child: SizedBox.square(
      dimension: 80,
      child: Semantics(
        button: true,
        label: 'Preview photo',
        child: GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog.fullscreen(
              child: SafeArea(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    InteractiveViewer(
                      maxScale: 5,
                      child: _image(preview: true),
                    ),
                    const Align(
                      alignment: Alignment.topRight,
                      child: CloseButton(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          child: _image(),
        ),
      ),
    ),
  );
}
