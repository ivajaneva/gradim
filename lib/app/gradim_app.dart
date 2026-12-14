import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/result/failure.dart';
import '../core/result/result.dart';
import '../ui/login/login_view_model.dart';
import 'router.dart';
import 'session.dart';

/// The app: theme and screens.
class GradimApp extends ConsumerWidget {
  const GradimApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // An account without a profile has no role and no company, so it sees
    // no data. Sign it out, both right after sign-in and after a restart.
    ref.listen(currentProfileProvider, (_, next) {
      // Only a finished load: while reloading, the old value is kept.
      if (next case AsyncData(value: Failed(failure: Failure.notFound))) {
        ref.read(loginViewModelProvider.notifier).rejectAccountWithoutProfile();
      }
    });

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Gradim',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepOrange),
        useMaterial3: true,
      ),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
