import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../core/result/result.dart';
import '../../models/defect.dart';
import '../core/app_card.dart';
import '../core/defect_labels.dart';
import '../core/status_badge.dart';
import 'task_defects_view_model.dart';

/// Open defects of a task, shown on the task details (06). Shows nothing
/// while loading, on an error or when the task has no open defects, so the
/// task details stay usable either way.
class TaskDefectsCard extends ConsumerWidget {
  const TaskDefectsCard({super.key, required this.taskId, this.onOpen});

  final String taskId;

  /// Opens the details of a defect.
  final ValueChanged<String>? onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(taskDefectsViewModelProvider(taskId)).value;
    final defects = result is Success<List<DefectSummary>>
        ? result.value
        : const <DefectSummary>[];
    if (defects.isEmpty) return const SizedBox.shrink();

    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: AppColors.red,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    defects.length == 1
                        ? '1 open defect'
                        : '${defects.length} open defects',
                    style: text.titleSmall?.copyWith(color: AppColors.red),
                  ),
                ],
              ),
            ),
            for (final defect in defects)
              ListTile(
                minTileHeight: minTapSize,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                title: Text(
                  defect.note ?? defect.code,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium,
                ),
                subtitle: Text(
                  [
                    defect.code,
                    if (defect.apartmentLabel case final label?) 'Apt $label',
                  ].join(' · '),
                  style: text.bodySmall,
                ),
                trailing: StatusBadge(
                  defect.status.label,
                  tone: defect.status.tone,
                ),
                onTap: onOpen == null ? null : () => onOpen!(defect.id),
              ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
