import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/result/failure.dart';
import '../../core/result/result.dart';
import '../../repositories/auth_repository.dart';

/// Why the user is still on the sign-in screen.
enum LoginError {
  invalidCredentials,
  noConnection,

  /// Signed in, but the account has no profile (no role, no company).
  accountNotSetUp,
  unknown,
}

/// Gives the sign-in screen its view model. It does not depend on the
/// signed-in user, so its message stays visible after a sign-out.
final loginViewModelProvider =
    AsyncNotifierProvider<LoginViewModel, LoginError?>(LoginViewModel.new);

/// State and actions of the sign-in screen: null when there is nothing to
/// report, otherwise the error to show.
class LoginViewModel extends AsyncNotifier<LoginError?> {
  /// Synchronous, so the screen starts ready and a message set right after
  /// creation is not overwritten.
  @override
  FutureOr<LoginError?> build() => null;

  /// Signs in. On success the router leaves the sign-in screen as soon as
  /// the profile is loaded.
  Future<void> signIn({required String email, required String password}) async {
    state = const AsyncLoading();
    final result = await ref
        .read(authRepositoryProvider)
        .signIn(email: email, password: password);
    if (!ref.mounted) return;
    state = AsyncData(switch (result) {
      Success() => null,
      Failed(failure: Failure.invalidCredentials) =>
        LoginError.invalidCredentials,
      Failed(failure: Failure.noConnection) => LoginError.noConnection,
      Failed() => LoginError.unknown,
    });
  }

  /// Signs out an account without a profile and tells the user why.
  Future<void> rejectAccountWithoutProfile() async {
    state = const AsyncData(LoginError.accountNotSetUp);
    await ref.read(authRepositoryProvider).signOut();
  }
}
