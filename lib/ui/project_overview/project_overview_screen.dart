import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/project_summary.dart';
import '../core/app_card.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/screen_header.dart';
import '../core/status_badge.dart';
import 'project_overview_view_model.dart';

/// Screen 03: the state of one project, with shortcuts to its work plan and
/// defects.
class ProjectOverviewScreen extends ConsumerWidget {
  const ProjectOverviewScreen({
    super.key,
    required this.projectId,
    required this.onOpenWorkPlan,
    required this.onOpenDefects,
  });

  final String projectId;

  /// Opens the work plan of this project. Gets the project name.
  final void Function(String projectName) onOpenWorkPlan;

  /// Opens the defects: reporting one and the list of open defects.
  final VoidCallback onOpenDefects;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = projectOverviewViewModelProvider(projectId);
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    final project = switch (state.value) {
      Success(:final value) => value,
      _ => null,
    };

    return Scaffold(
      appBar: ScreenHeader(
        title: project?.name ?? 'Project',
        subtitle: project == null ? null : _subtitle(project),
      ),
      body: state.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(failure: Failure.unknown, onRetry: viewModel.reload),
        data: (result) => switch (result) {
          Success(:final value) => _Overview(
            project: value,
            onRefresh: viewModel.reload,
            onOpenWorkPlan: () => onOpenWorkPlan(value.name),
            onOpenDefects: onOpenDefects,
          ),
          Failed(:final failure) => ErrorState(
            failure: failure,
            message: failure == Failure.notFound ? 'Project not found.' : null,
            onRetry: viewModel.reload,
          ),
        },
      ),
    );
  }
}

/// The emoji for a warning is drawn black on some phones, so this is an icon
/// that is always yellow.
Widget _warningIcon(double size) =>
    Icon(Icons.warning_rounded, color: const Color(0xFFF5B301), size: size);

const _typeLabels = {
  'residential_building': 'Residential building',
  'house': 'House',
  'apartment_renovation': 'Apartment renovation',
  'commercial_space': 'Commercial space',
};

String _subtitle(ProjectSummary project) {
  final type = _typeLabels[project.type] ?? project.type;
  return '$type · ${project.address}';
}

/// The content when the project has loaded: progress card, two shortcuts and
/// the open defects tile. Pulling down reloads it.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.project,
    required this.onRefresh,
    required this.onOpenWorkPlan,
    required this.onOpenDefects,
  });

  final ProjectSummary project;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenWorkPlan;
  final VoidCallback onOpenDefects;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        // Without this, a short list cannot be pulled down to refresh.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _ProgressCard(project: project),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ShortcutTile(
                  leading: const Text('📋', style: TextStyle(fontSize: 26)),
                  label: 'Work plan',
                  onTap: onOpenWorkPlan,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ShortcutTile(
                  leading: _warningIcon(26),
                  label: 'Report defect',
                  onTap: onOpenDefects,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppCard(
            onTap: onOpenDefects,
            child: Row(
              children: [
                _warningIcon(24),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Open defects',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${project.openDefects}',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.project});

  final ProjectSummary project;

  @override
  Widget build(BuildContext context) {
    final percent = (project.progress * 100).round();
    final late = project.overdueTasks;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 112,
                height: 112,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: project.progress,
                        strokeWidth: 14,
                        strokeCap: StrokeCap.round,
                        color: AppColors.orange,
                        backgroundColor: AppColors.border,
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$percent%',
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const Text(
                          'completed',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _Counter(
                      label: 'Completed',
                      value: '${project.completedTasks} / ${project.totalTasks}',
                    ),
                    _Counter(
                      label: 'In progress',
                      value: '${project.inProgressTasks}',
                    ),
                    _Counter(
                      label: 'Not started',
                      value: '${project.notStartedTasks}',
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (late > 0) ...[
            const SizedBox(height: 12),
            StatusBadge(
              late == 1 ? '1 task late' : '$late tasks late',
              tone: BadgeTone.red,
            ),
          ],
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.muted)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({
    required this.leading,
    required this.label,
    required this.onTap,
  });

  final Widget leading;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        children: [
          // The same height for an emoji and for an icon.
          SizedBox(height: 32, child: Center(child: leading)),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}