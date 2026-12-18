import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';

import '../../app/theme.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../core/app_card.dart';
import '../core/defect_labels.dart';
import '../core/empty_state.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/screen_header.dart';
import '../core/status_badge.dart';
import 'defects_view_model.dart';

/// Screen 12: the defect list (#25). With [projectId] the defects of one
/// project (from the project overview), without it the defects of all the
/// user's projects (the Defects tab). Without search and statistics.
class DefectsScreen extends ConsumerStatefulWidget {
  const DefectsScreen({super.key, this.projectId, this.projectName});

  final String? projectId;
  final String? projectName;

  @override
  ConsumerState<DefectsScreen> createState() => _DefectsScreenState();
}

class _DefectsScreenState extends ConsumerState<DefectsScreen> {
  /// Null shows all statuses.
  DefectStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final provider = defectsViewModelProvider(widget.projectId);
    final state = ref.watch(provider);
    final vm = ref.read(provider.notifier);
    final result = state.value;
    final defects = result is Success<List<DefectSummary>>
        ? result.value
        : null;

    return Scaffold(
      appBar: ScreenHeader(
        title: 'Defects',
        subtitle: defects == null ? null : _subtitle(defects),
      ),
      body: state.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(failure: Failure.unknown, onRetry: vm.reload),
        data: (result) => switch (result) {
          Failed(:final failure) => ErrorState(
            failure: failure,
            onRetry: vm.reload,
          ),
          Success(value: final defects) => _list(defects, vm),
        },
      ),
    );
  }

  /// "Liman 4 · 5 active" or "All projects · 12 active".
  String _subtitle(List<DefectSummary> defects) {
    final name =
        widget.projectName ??
        (widget.projectId == null
            ? 'All projects'
            : defects.firstOrNull?.projectName);
    final active = defects.where((d) => d.isActive).length;
    return [?name, '$active active'].join(' · ');
  }

  Widget _list(List<DefectSummary> defects, DefectsViewModel vm) {
    final shown = _filter == null
        ? defects
        : defects.where((d) => d.status == _filter).toList();
    return RefreshIndicator(
      onRefresh: vm.reload,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 6,
              children: [
                _chip('All ${defects.length}', null),
                for (final status in DefectStatus.values)
                  _chip(
                    '${status.label} '
                    '${defects.where((d) => d.status == status).length}',
                    status,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (shown.isEmpty)
            SizedBox(
              height: 320,
              child: EmptyState(
                title: defects.isEmpty
                    ? 'No defects.'
                    : 'No defects with this status.',
                icon: Icons.check_circle_outline,
                message: defects.isEmpty
                    ? 'Report a defect from a task when the work is not done right.'
                    : null,
              ),
            ),
          for (final defect in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _DefectCard(
                defect,
                showProject: widget.projectId == null,
                onTap: () => context.push(
                  AppRoutes.defectDetails(
                    defect.id,
                    projectId: widget.projectId,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _chip(String label, DefectStatus? status) => ChoiceChip(
    label: Text(label),
    selected: _filter == status,
    showCheckmark: false,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    shape: const StadiumBorder(),
    onSelected: (_) => setState(() => _filter = status),
  );
}

class _DefectCard extends StatelessWidget {
  const _DefectCard(this.defect, {required this.showProject, this.onTap});

  final DefectSummary defect;
  final VoidCallback? onTap;

  /// In the Defects tab the list has defects of several projects.
  final bool showProject;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: AppColors.muted);
    final location = [
      if (showProject) defect.projectName,
      if (defect.apartmentLabel case final label?) 'Apt $label',
      ?defect.roomTypeName,
    ].join(' · ');

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Thumbnail(defect.imageUrl),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${defect.code} · ${defect.severity.label}',
                        style: text.labelMedium?.copyWith(
                          color:
                              defect.severity.index >= DefectSeverity.high.index
                              ? defect.severity.tone.foreground
                              : AppColors.muted,
                        ),
                      ),
                    ),
                    StatusBadge(defect.status.label, tone: defect.status.tone),
                  ],
                ),
                Text(
                  defect.note ?? defect.taskActivity,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall,
                ),
                if (location.isNotEmpty)
                  Text(
                    location,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                Row(
                  children: [
                    const Icon(
                      Icons.engineering_outlined,
                      size: 16,
                      color: AppColors.muted,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        defect.contractorName ?? 'No contractor',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ),
                    _Age(defect),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// How long the defect is open, or how late its repair is.
class _Age extends StatelessWidget {
  const _Age(this.defect);

  final DefectSummary defect;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    if (defect.isOverdue && defect.dueDate != null) {
      final days = daysLate(defect.dueDate!, DateTime.now());
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            size: 16,
            color: AppColors.red,
          ),
          const SizedBox(width: 2),
          Text('Late $days d', style: style?.copyWith(color: AppColors.red)),
        ],
      );
    }
    return Text(
      defectAge(defect.createdAt, DateTime.now()),
      style: style?.copyWith(color: AppColors.muted),
    );
  }
}

/// Whole days from [dueDate] to the local date of [now], at least 1 (the
/// server already said the defect is late). Counted on UTC dates, so a day
/// with a clock change still counts as one day.
int daysLate(DateTime dueDate, DateTime now) {
  final due = DateTime.utc(dueDate.year, dueDate.month, dueDate.day);
  final today = DateTime.utc(now.year, now.month, now.day);
  final days = today.difference(due).inDays;
  return days < 1 ? 1 : days;
}

/// "now", "3 h", "5 d": how long ago a defect was reported.
String defectAge(DateTime createdAt, DateTime now) {
  final age = now.difference(createdAt);
  if (age.inHours < 1) return 'now';
  if (age.inDays < 1) return '${age.inHours} h';
  return '${age.inDays} d';
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.url);

  final String? url;

  @override
  Widget build(BuildContext context) {
    const placeholder = ColoredBox(
      color: AppColors.border,
      child: Icon(Icons.image_not_supported_outlined, color: AppColors.muted),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox.square(
        dimension: 64,
        child: url == null
            ? placeholder
            : Image.network(
                url!,
                fit: BoxFit.cover,
                cacheWidth: 192,
                errorBuilder: (context, error, stackTrace) => placeholder,
              ),
      ),
    );
  }
}
