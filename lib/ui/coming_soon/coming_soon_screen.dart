import 'package:flutter/material.dart';

import '../core/empty_state.dart';
import '../core/screen_header.dart';

/// Placeholder for a tab whose screens are not built yet.
class ComingSoonScreen extends StatelessWidget {
  const ComingSoonScreen({super.key, required this.title, required this.icon});

  final String title;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ScreenHeader(title: title),
      body: EmptyState(
        icon: icon,
        title: 'Coming soon',
        message: 'This part of the app is not ready yet.',
      ),
    );
  }
}
