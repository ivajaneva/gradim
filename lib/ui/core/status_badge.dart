import 'package:flutter/material.dart';

/// Color of a [StatusBadge]. Which status gets which tone is decided by
/// each screen, e.g. late = red, on schedule = green, in progress = orange.
///
/// Backgrounds are from the mockups. The text of red, green, blue and yellow
/// is a bit darker than in the mockups, so the small text has a contrast of
/// at least 4.5:1 (WCAG AA).
enum BadgeTone {
  red(Color(0xFFFDE8E6), Color(0xFFB91C1C)),
  green(Color(0xFFE3F6E9), Color(0xFF166534)),
  gray(Color(0xFFEFF0F2), Color(0xFF4B5563)),
  blue(Color(0xFFE5EDFD), Color(0xFF1D4ED8)),
  orange(Color(0xFFFDEEDD), Color(0xFFC2410C)),
  purple(Color(0xFFEFE9FD), Color(0xFF6D28D9)),
  yellow(Color(0xFFFDF3D6), Color(0xFF854D0E));

  const BadgeTone(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// Small colored label with a status, e.g. "In progress" or "Late 4 d".
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, {super.key, required this.tone});

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: tone.foreground),
        ),
      ),
    );
  }
}
