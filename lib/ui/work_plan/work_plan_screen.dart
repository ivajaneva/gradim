import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/task_summary.dart';
import '../core/app_card.dart';
import '../core/empty_state.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/screen_header.dart';
import 'work_plan_view_model.dart';

class WorkPlanScreen extends ConsumerWidget {
  const WorkPlanScreen({
    super.key,
    required this.projectId,
    this.projectName,
    this.onAddTask,
    this.onOpenTask,
  });

  final String projectId;
  final String? projectName;
  final Future<bool?> Function()? onAddTask;
  final Future<bool?> Function(String taskId)? onOpenTask;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = workPlanViewModelProvider(projectId);
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);

    final result = state.value;
    final plan = result is Success<WorkPlanState> ? result.value : null;

    final subtitle = [
      if (projectName != null && projectName!.isNotEmpty) projectName!,
      if (plan != null) '${plan.totalTaskCount} tasks',
    ].join(' · ');

    return Scaffold(
      appBar: ScreenHeader(
        title: 'Work plan',
        subtitle: subtitle.isEmpty ? null : subtitle,
        actions: [
          // Round orange button, as in the mockup.
          IconButton.filled(
            tooltip: 'Add task',
            icon: const Icon(Icons.add),
            onPressed: onAddTask == null
                ? null
                : () async {
                    final created = await onAddTask!();

                    if (context.mounted && created == true) {
                      await ref.read(provider.notifier).reload();
                    }
                  },
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            style: headerButtonStyle,
            icon: const Icon(Icons.more_horiz),
            enabled: plan != null && !state.isLoading,
            onSelected: (value) {
              if (value == 'manage_phases') {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useSafeArea: true,
                  // A drag can dismiss the route without consulting PopScope.
                  enableDrag: false,
                  showDragHandle: false,
                  builder: (_) => _ManagePhasesSheet(projectId: projectId),
                );
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'manage_phases',
                child: Text('Manage phases'),
              ),
            ],
          ),
        ],
      ),
      body: state.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(failure: Failure.unknown, onRetry: viewModel.reload),
        data: (result) => switch (result) {
          Success(:final value) => _PhaseList(
            value,
            onOpenTask: onOpenTask == null
                ? null
                : (taskId) async {
                    final changed = await onOpenTask!(taskId);

                    if (context.mounted && changed == true) {
                      await ref.read(provider.notifier).reload();
                    }
                  },
          ),
          Failed(:final failure) => ErrorState(
            failure: failure,
            message: _messageFor(failure),
            onRetry: viewModel.reload,
          ),
        },
      ),
    );
  }
}

class _ManagePhasesSheet extends ConsumerStatefulWidget {
  const _ManagePhasesSheet({required this.projectId});

  final String projectId;

  @override
  ConsumerState<_ManagePhasesSheet> createState() => _ManagePhasesSheetState();
}

class _ManagePhasesSheetState extends ConsumerState<_ManagePhasesSheet> {
  String? _pendingPhaseId;
  String? _errorMessage;

  Future<void> _togglePhase(PhaseGroup group, bool isActive) async {
    if (_pendingPhaseId != null) return;

    if (!isActive && group.tasks.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Deactivate phase?'),
          content: Text(
            '${group.phase.name ?? 'This phase'} contains '
            '${group.totalCount} ${group.totalCount == 1 ? 'task' : 'tasks'}. '
            'The phase and its tasks will be hidden from the '
            'work plan, but they will not be deleted. '
            'You can activate the phase again at any time.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Deactivate'),
            ),
          ],
        ),
      );

      if (!mounted || confirmed != true) return;
    }

    setState(() {
      _pendingPhaseId = group.phase.id;
      _errorMessage = null;
    });

    try {
      final result = await ref
          .read(workPlanViewModelProvider(widget.projectId).notifier)
          .setActive(group.phase.id, isActive);

      if (!mounted) return;

      if (result case Failed(:final failure)) {
        setState(() {
          _errorMessage = _messageFor(failure);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not update the phase.';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _pendingPhaseId = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workPlanViewModelProvider(widget.projectId));
    final theme = Theme.of(context);
    final result = state.value;
    final plan = result is Success<WorkPlanState> ? result.value : null;

    return PopScope(
      canPop: _pendingPhaseId == null,
      child: SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.8,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Manage phases',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: _pendingPhaseId != null
                          ? null
                          : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Choose which phases appear in the work plan.'),
                ),
              ),
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              const Divider(height: 1),
              Expanded(
                child: state.isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : plan == null
                    ? const Center(child: Text('Could not load phases.'))
                    : plan.allPhases.isEmpty
                    ? const Center(child: Text('No phases available.'))
                    : ListView.separated(
                        itemCount: plan.allPhases.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final group = plan.allPhases[index];
                          final isPending = _pendingPhaseId == group.phase.id;

                          return SwitchListTile(
                            key: ValueKey('manage-phase-${group.phase.id}'),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                            ),
                            title: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    group.phase.name ?? 'Unnamed phase',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${group.completedCount}/${group.totalCount}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                            secondary: isPending
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : null,
                            value: group.phase.isActive,
                            onChanged: _pendingPhaseId != null
                                ? null
                                : (value) => _togglePhase(group, value),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhaseList extends StatelessWidget {
  const _PhaseList(this.plan, {this.onOpenTask});

  final WorkPlanState plan;
  final Future<void> Function(String taskId)? onOpenTask;

  @override
  Widget build(BuildContext context) {
    final phases = plan.activePhases;
    if (phases.isEmpty) {
      return const EmptyState(
        title: 'No active phases.',
        icon: Icons.layers_outlined,
        message: 'Turn phases on in the menu, under Manage phases.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: phases.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final group = phases[index];

        return _PhaseSection(group: group, onOpenTask: onOpenTask);
      },
    );
  }
}

class _PhaseSection extends StatelessWidget {
  const _PhaseSection({required this.group, this.onOpenTask});

  final PhaseGroup group;
  final Future<void> Function(String taskId)? onOpenTask;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      padding: EdgeInsets.zero,
      child: ExpansionTile(
        key: PageStorageKey(group.phase.id),
        initiallyExpanded: group.completedCount < group.totalCount,
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        minTileHeight: kMinInteractiveDimension,
        shape: const Border(),
        title: Row(
          children: [
            Expanded(
              child: Text(
                group.phase.name ?? 'Unnamed phase',
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${group.completedCount}/${group.totalCount}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        children: [
          for (var i = 0; i < group.tasks.length; i++) ...[
            const Divider(indent: 16, endIndent: 16),
            _TaskTile(
              task: group.tasks[i],
              onTap: onOpenTask == null
                  ? null
                  : () async {
                      await onOpenTask!(group.tasks[i].taskId);
                    },
            ),
          ],
        ],
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, this.onTap});

  final TaskSummary task;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      minTileHeight: minTapSize,
      minVerticalPadding: 6,
      minLeadingWidth: 16,
      horizontalTitleGap: 10,
      leading: _TaskStatusIndicator(task.status),
      title: Text(task.title, style: theme.textTheme.titleSmall),
      subtitle: task.contractorName == null
          ? null
          : Text(task.contractorName!, style: theme.textTheme.bodySmall),
      trailing: task.agreedPrice == null
          ? null
          : Text(
              _formatPrice(task.agreedPrice!),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
      onTap: onTap,
    );
  }
}

class _TaskStatusIndicator extends StatelessWidget {
  const _TaskStatusIndicator(this.status);

  final TaskStatus status;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (status) {
      TaskStatus.notStarted => (
        Icons.circle_outlined,
        AppColors.inactive,
        'Not started',
      ),
      TaskStatus.inProgress => (
        Icons.contrast,
        AppColors.orange,
        'In progress',
      ),
      TaskStatus.completed => (Icons.circle, AppColors.green, 'Completed'),
    };

    return Tooltip(
      message: label,
      child: Icon(icon, color: color, size: 16),
    );
  }
}

String _formatPrice(double price) {
  final parts = price.toStringAsFixed(2).split('.');
  final grouped = parts.first.replaceAllMapped(
    RegExp(r'\d(?=(\d{3})+$)'),
    (match) => '${match[0]}.',
  );
  return parts.last == '00' ? grouped : '$grouped,${parts.last}';
}

String _messageFor(Failure failure) => switch (failure) {
  Failure.noConnection => 'No connection to the server.',
  Failure.noPermission => 'You do not have permission to see this.',
  Failure.notAuthenticated => 'Please sign in again.',
  Failure.notFound => 'Work plan not found.',
  _ => 'Something went wrong.',
};
