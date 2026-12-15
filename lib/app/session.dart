import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/result/failure.dart';
import '../core/result/result.dart';
import '../models/profile.dart';
import '../repositories/auth_repository.dart';

/// Id of the signed-in user, or null when nobody is signed in.
///
/// Every repository provider with user data watches it, so a sign-out or a
/// different user rebuilds the repositories and every view model that uses
/// them. No data of the previous user is left behind.
final currentUserIdProvider =
    AsyncNotifierProvider<CurrentUserId, String?>(CurrentUserId.new);

/// Follows the session changes reported by Supabase.
class CurrentUserId extends AsyncNotifier<String?> {
  @override
  FutureOr<String?> build() {
    final auth = ref.watch(authRepositoryProvider);
    // Subscribed once. Supabase replays earlier events to a new listener;
    // they only set the same id again, which notifies nobody.
    final subscription = auth.userIdChanges.listen(
      (_) => state = AsyncData(auth.currentUserId),
      // Offline token refreshes are reported as errors. The session stays.
      onError: (Object _) {},
    );
    ref.onDispose(subscription.cancel);
    return auth.currentUserId;
  }
}

/// Gives the app the signed-in user's profile.
final currentProfileProvider =
    AsyncNotifierProvider<CurrentProfile, Result<Profile>>(CurrentProfile.new);

/// Profile of the signed-in user (name, role, company), loaded again when
/// the user changes.
class CurrentProfile extends AsyncNotifier<Result<Profile>> {
  @override
  Future<Result<Profile>> build() async {
    final userId = ref.watch(currentUserIdProvider).value;
    if (userId == null) {
      return const Failed(Failure.notAuthenticated);
    }
    return ref.watch(authRepositoryProvider).currentProfile();
  }

  /// Loads the profile again, e.g. after a connection problem.
  Future<void> reload() async {
    state = const AsyncLoading();
    final result = await ref.read(authRepositoryProvider).currentProfile();
    if (!ref.mounted) return;
    state = AsyncData(result);
  }
}
