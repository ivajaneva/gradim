import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/result/failure.dart';
import '../core/result/result.dart';
import '../models/profile.dart';

/// Gives the same AuthRepository to everyone who asks for it.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(Supabase.instance.client),
);

/// Sign-in, sign-out and the signed-in user's profile.
class AuthRepository {
  const AuthRepository(this._client);

  final SupabaseClient _client;

  /// Id of the signed-in user, or null when nobody is signed in.
  String? get currentUserId => _client.auth.currentUser?.id;

  /// Emits the user id each time the session changes (null after sign-out).
  Stream<String?> get userIdChanges =>
      _client.auth.onAuthStateChange.map((state) => state.session?.user.id);

  /// Signs in with email and password.
  Future<Result<void>> signIn({
    required String email,
    required String password,
  }) {
    return guard(() async {
      await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    });
  }

  /// Signs out. Works offline too: the session on the device is removed
  /// before the server is told, so a missing connection is not an error.
  Future<Result<void>> signOut() async {
    final result = await guard(() => _client.auth.signOut());
    return switch (result) {
      Failed(failure: Failure.noConnection) => const Success(null),
      _ => result,
    };
  }

  /// Profile of the signed-in user. [Failure.notFound] when the account
  /// has no profile row (no role and no company).
  Future<Result<Profile>> currentProfile() {
    return guard(() async {
      final userId = currentUserId;
      if (userId == null) {
        throw const AuthException('Not signed in');
      }
      final row = await _client
          .from('profile')
          .select('id, full_name, role, company_id, phone')
          .eq('id', userId)
          .single();
      return Profile.fromJson(row);
    });
  }
}
