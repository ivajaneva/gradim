import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/profile.dart';
import '../core/app_card.dart';
import '../core/error_state.dart';
import '../core/loading_state.dart';
import '../core/screen_header.dart';
import 'projects_view_model.dart';

/// First screen after sign-in. Temporary: the project list comes in #9.
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(projectsViewModelProvider);
    final viewModel = ref.read(projectsViewModelProvider.notifier);

    return Scaffold(
      appBar: ScreenHeader(
        title: 'Projects',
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
        ],
      ),
      body: state.when(
        loading: () => const LoadingState(),
        error: (_, _) =>
            ErrorState(failure: Failure.unknown, onRetry: viewModel.reload),
        data: (result) => switch (result) {
          Success(:final value) => _Greeting(value),
          Failed(:final failure) => ErrorState(
            failure: failure,
            onRetry: viewModel.reload,
          ),
        },
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting(this.profile);

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Hello, ${profile.fullName}', style: textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                profile.isDirector ? 'Director' : 'Engineer',
                style: textTheme.bodySmall,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton(
          onPressed: () => context.push(AppRoutes.roomTypes),
          child: const Text('Room types'),
        ),
      ],
    );
  }
}
