import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'theme.dart';

/// The tabs of the bottom navigation, in their order on the screen.
enum AppTab {
  projects('Projects', Icons.home_outlined),
  calendar('Calendar', Icons.calendar_today_outlined),
  defects('Defects', Icons.warning_amber_rounded),
  material('Material', Icons.inventory_2_outlined),
  contractors('Contractors', Icons.person_outline);

  const AppTab(this.label, this.icon);

  final String label;

  /// Outlined, as in the mockups; the open tab is orange.
  final IconData icon;
}

/// Screens of a signed-in user with the bottom navigation. Each tab has its
/// own navigation stack, kept while another tab is open.
class AppShell extends StatelessWidget {
  const AppShell(this.navigationShell, {super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          // Tapping the open tab again goes back to its first screen.
          onDestinationSelected: (index) => navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          ),
          destinations: [
            for (final tab in AppTab.values)
              NavigationDestination(icon: Icon(tab.icon), label: tab.label),
          ],
        ),
      ),
    );
  }
}
