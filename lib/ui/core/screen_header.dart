import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Look of the round white buttons in the header (back, menu, search).
/// Use it for header actions, e.g. `IconButton(style: headerButtonStyle)`.
final ButtonStyle headerButtonStyle = IconButton.styleFrom(
  backgroundColor: AppColors.surface,
  foregroundColor: AppColors.text,
  minimumSize: const Size(minTapSize, minTapSize),
  fixedSize: const Size(minTapSize, minTapSize),
  shape: const CircleBorder(),
  elevation: 1,
  shadowColor: const Color(0x33000000),
);

/// Largest text scale in the header. Its height is fixed (it is a
/// `Scaffold.appBar`), so bigger text from the phone settings would not fit.
/// The rest of the screen scales without a limit.
const double _maxHeaderTextScale = 1.3;

/// Header of a screen, as in the mockups: a round back button (only when
/// there is a screen to go back to), title, optional subtitle and actions.
/// Use it as `Scaffold.appBar`.
class ScreenHeader extends StatelessWidget implements PreferredSizeWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;

  /// Buttons on the right, e.g. an IconButton with [headerButtonStyle].
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(78);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canGoBack = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;

    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        bottom: false,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _maxHeaderTextScale,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: Row(
              children: [
                if (canGoBack) ...[
                  BackButton(style: headerButtonStyle),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.headlineSmall,
                        ),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                for (final action in actions) ...[
                  const SizedBox(width: 8),
                  action,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
