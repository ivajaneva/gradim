import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/project_summary.dart';
import '../core/app_card.dart';
import '../core/empty_state.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/progress_line.dart';
import '../core/screen_header.dart';
import '../core/status_badge.dart';
import 'projects_view_model.dart';

/// Screen 01: the user's projects with their progress.
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(projectsViewModelProvider);
    final viewModel = ref.read(projectsViewModelProvider.notifier);
    final name = switch (state.value) {
      Success(:final value) => value.profile.fullName,
      _ => null,
    };

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 96,
        backgroundColor: AppColors.dark,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _today(),
              style: const TextStyle(fontSize: 14, color: Colors.white70),
            ),
            if (name != null)
              Text(
                'Hello, $name',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
          ],
        ),
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Menu',
            style: headerButtonStyle,
            icon: const Icon(Icons.more_horiz),
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: viewModel.signOut,
                child: const ListTile(
                  leading: Icon(Icons.logout),
                  title: Text('Sign out'),
                ),
              ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: state.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(failure: Failure.unknown, onRetry: viewModel.reload),
        data: (result) => switch (result) {
          Success(:final value) => _ProjectList(
            value.projects,
            onRefresh: viewModel.reload,
          ),
          Failed(:final failure) => ErrorState(
            failure: failure,
            onRetry: viewModel.reload,
          ),
        },
      ),
    );
  }
}

class _ProjectList extends StatelessWidget {
  const _ProjectList(this.projects, {required this.onRefresh});

  final List<ProjectSummary> projects;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'PROJECTS',
              style: TextStyle(
                color: AppColors.muted,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ),
          if (projects.isEmpty)
            const SizedBox(
              height: 320,
              child: EmptyState(title: 'No projects yet.'),
            ),
          for (final project in projects)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ProjectCard(project),
            ),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard(this.project);

  final ProjectSummary project;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () => context.push(AppRoutes.project(project.id)),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _CoverImage(project.imageUrl),
              const SizedBox(width: 14),
              Expanded(child: _ProjectInfo(project)),
              const SizedBox(width: 8),
              StatusBadge(
                project.isLate ? 'Late ${project.daysLate} d' : 'On track',
                tone: project.isLate ? BadgeTone.red : BadgeTone.green,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ProgressLine(
            value: project.progress,
            color: project.isLate ? AppColors.orange : AppColors.green,
          ),
          const SizedBox(height: 8),
          _PhasesRow(project),
        ],
      ),
    );
  }
}
class _CoverImage extends StatelessWidget {
  const _CoverImage(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: AppColors.border,
      child: Icon(Icons.apartment, color: AppColors.muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 64,
        height: 64,
        child: url == null
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => placeholder,
              ),
      ),
    );
  }
}

class _ProjectInfo extends StatelessWidget {
  const _ProjectInfo(this.project);

  final ProjectSummary project;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.muted);
    final size = [
      if (project.floorCount > 0) _count(project.floorCount, 'floor'),
      if (project.apartmentCount > 0)
        _count(project.apartmentCount, 'apartment'),
    ].join(' · ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          project.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        if (project.address != null)
          Text(
            project.address!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        if (size.isNotEmpty) Text(size, style: muted),
      ],
    );
  }
}

class _PhasesRow extends StatelessWidget {
  const _PhasesRow(this.project);

  final ProjectSummary project;

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: AppColors.muted);
    final phases = project.phasesInProgress.isEmpty
        ? ''
        : 'Phase: ${project.phasesInProgress.join(' · ')}';

    return Row(
      children: [
        Expanded(
          child: Text(
            phases,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: muted,
          ),
        ),
        const Text('👷 '),
        Text(_count(project.engineerCount, 'engineer'), style: muted),
      ],
    );
  }
}

/// "1 floor", "5 floors".
String _count(int number, String word) =>
    number == 1 ? '$number $word' : '$number ${word}s';

/// Today's date for the header, e.g. "Thursday, 17 December".
String _today() {
  const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final now = DateTime.now();
  return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
}
