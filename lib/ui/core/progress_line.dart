import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Progress bar with the percentage on the right, e.g. the progress of a
/// project (screen 01) or of a phase (screen 04).
class ProgressLine extends StatelessWidget {
  const ProgressLine({
    super.key,
    required this.value,
    this.color = AppColors.orange,
    this.showPercent = true,
    this.semanticsLabel = 'Progress',
  });

  /// Share of the work done, from 0 to 1. Values outside are clamped.
  final double value;
  final Color color;
  final bool showPercent;

  /// What the screen reader says before the percentage.
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final done = value.isNaN ? 0.0 : value.clamp(0.0, 1.0);
    final percent = '${(done * 100).round()}%';
    // Read as one item, e.g. "Progress, 62%".
    return Semantics(
      label: semanticsLabel,
      value: percent,
      child: ExcludeSemantics(child: _build(context, done, percent)),
    );
  }

  Widget _build(BuildContext context, double done, String percent) {
    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 8,
        child: ColoredBox(
          color: AppColors.border,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: done,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!showPercent) return bar;

    return Row(
      children: [
        Expanded(child: bar),
        const SizedBox(width: 10),
        Text(
          percent,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
