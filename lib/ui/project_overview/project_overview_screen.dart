import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/project_summary.dart';
import '../core/app_card.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/progress_line.dart';
import '../core/screen_header.dart';
import '../core/status_badge.dart';
import 'project_overview_view_model.dart';

/// Screen 03: the state of one project, with shortcuts to its work plan,
/// defects, material and calendar.
class ProjectOverviewScreen extends ConsumerWidget {
  const ProjectOverviewScreen({
    super.key,
    required this.projectId,
    required this.onOpenWorkPlan,
    required this.onReportDefect,
    required this.onOpenDefects,
    required this.onOpenMaterial,
    required this.onOpenCalendar,
  });

  final String projectId;

  /// Opens the work plan of this project. Gets the project name.
  final void Function(String projectName) onOpenWorkPlan;

  /// Opens the defect form (10). Gets the project name.
  final void Function(String projectName) onReportDefect;

  /// Opens the defect list of this project (12). Gets the project name.
  final void Function(String projectName) onOpenDefects;

  /// Opens the material (requesting it and the overview).
  final VoidCallback onOpenMaterial;

  /// Opens the calendar (a new appointment).
  final VoidCallback onOpenCalendar;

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
            onReportDefect: () => onReportDefect(value.name),
            onOpenDefects: () => onOpenDefects(value.name),
            onOpenMaterial: onOpenMaterial,
            onOpenCalendar: onOpenCalendar,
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
  final address = project.address;
  return address == null ? type : '$type · $address';
}

/// Shown where there is no data yet (finance, requests, appointments).
const _noValue = '–';

/// The content when the project has loaded. Pulling down reloads it.
class _Overview extends StatelessWidget {
  const _Overview({
    required this.project,
    required this.onRefresh,
    required this.onOpenWorkPlan,
    required this.onReportDefect,
    required this.onOpenDefects,
    required this.onOpenMaterial,
    required this.onOpenCalendar,
  });

  final ProjectSummary project;
  final Future<void> Function() onRefresh;
  final VoidCallback onOpenWorkPlan;
  final VoidCallback onReportDefect;
  final VoidCallback onOpenDefects;
  final VoidCallback onOpenMaterial;
  final VoidCallback onOpenCalendar;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        // Without this, a short list cannot be pulled down to refresh.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _ProgressCard(project: project, onTap: onOpenWorkPlan),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ShortcutTile(
                  leading: _warningIcon(26),
                  label: 'Report defect',
                  onTap: onReportDefect,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ShortcutTile(
                  leading: const Text('📦', style: TextStyle(fontSize: 26)),
                  label: 'Request material',
                  onTap: onOpenMaterial,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ShortcutTile(
                  leading: const Text('📊', style: TextStyle(fontSize: 26)),
                  label: 'Material overview',
                  onTap: onOpenMaterial,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ShortcutTile(
                  leading: const Text('📅', style: TextStyle(fontSize: 26)),
                  label: 'New appointment',
                  onTap: onOpenCalendar,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const _FinanceCard(),
          const SizedBox(height: 16),
          const Text(
            'OPEN',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _OpenTile(
                  dotColor: AppColors.red,
                  value: '${project.openDefects}',
                  label: 'defects',
                  onTap: onOpenDefects,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _OpenTile(
                  dotColor: Color(0xFFF59E0B),
                  value: _noValue,
                  label: 'requests',
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: _OpenTile(
                  dotColor: Color(0xFF3B82F6),
                  value: _noValue,
                  label: 'appointments today',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Progress ring and counters. Tapping the card opens the work plan.
class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.project, required this.onTap});

  final ProjectSummary project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final percent = (project.progress * 100).round();
    final late = project.overdueTasks;

    return AppCard(
      onTap: onTap,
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
                      value:
                          '${project.completedTasks} / ${project.totalTasks}',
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
          const SizedBox(height: 12),
          Row(
            children: [
              if (late > 0)
                StatusBadge(
                  late == 1 ? '1 task late' : '$late tasks late',
                  tone: BadgeTone.red,
                ),
              const Spacer(),
              // Shows that the whole card can be tapped.
              const Text(
                'Work plan',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.orange,
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 18,
                color: AppColors.orange,
              ),
            ],
          ),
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
        children: [
          // A long label is cut instead of overflowing the row.
          Expanded(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
          const SizedBox(width: 8),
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
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      child: Column(
        children: [
          // The same height for an emoji and for an icon.
          SizedBox(height: 32, child: Center(child: leading)),
          const SizedBox(height: 6),
          // Two lines for every label, so the tiles are equally high.
          SizedBox(
            height: 32,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

/// Finance of the project. There is no data for it yet, so the values are "–".
class _FinanceCard extends StatelessWidget {
  const _FinanceCard();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Project finance',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          SizedBox(height: 8),
          _Counter(label: 'Agreed with contractors', value: _noValue),
          _Counter(label: 'Paid for completed tasks', value: _noValue),
          _Counter(label: 'Material (spent)', value: _noValue),
          SizedBox(height: 8),
          ProgressLine(value: 0, showPercent: false),
        ],
      ),
    );
  }
}

/// A small tile of the OPEN row: a coloured dot, a number and what it counts.
class _OpenTile extends StatelessWidget {
  const _OpenTile({
    required this.dotColor,
    required this.value,
    required this.label,
    this.onTap,
  });

  final Color dotColor;
  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          // Room for two lines, so the three tiles are equally high.
          SizedBox(
            height: 32,
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
