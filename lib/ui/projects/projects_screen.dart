import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../models/profile.dart';
import 'projects_view_model.dart';

/// First screen after sign-in. Temporary: the project list comes in #9.
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(projectsViewModelProvider);
    final viewModel = ref.read(projectsViewModelProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Projects'),
        actions: [
          PopupMenuButton<void>(
            tooltip: 'Menu',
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
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: state.when(
            loading: () => const CircularProgressIndicator(),
            error: (_, _) => _Retry(
              'Something went wrong.',
              onRetry: viewModel.reload,
            ),
            data: (result) => switch (result) {
              Success(:final value) => _Greeting(value),
              Failed(:final failure) => _Retry(
                  failure == Failure.noConnection
                      ? 'No connection to the server.'
                      : 'Something went wrong.',
                  onRetry: viewModel.reload,
                ),
            },
          ),
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting(this.profile);

  final Profile profile;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Hello, ${profile.fullName}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(profile.isDirector ? 'Director' : 'Engineer'),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: () => context.push(AppRoutes.roomTypes),
          child: const Text('Room types'),
        ),
      ],
    );
  }
}

class _Retry extends StatelessWidget {
  const _Retry(this.text, {required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(text, textAlign: TextAlign.center),
        const SizedBox(height: 16),
        FilledButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    );
  }
}
