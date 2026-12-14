import 'dart:async';

import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/profile.dart';
import 'package:gradim/repositories/auth_repository.dart';

const directorProfile = Profile(
  id: 'director-id',
  fullName: 'Marko Jović',
  role: UserRole.director,
  companyId: 'company-id',
);

/// Signs in and out without Supabase. A sign-in succeeds when
/// [signInResult] is a Success; the profile comes from [profileResult].
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({
    String? signedInAs,
    this.signInResult = const Success(null),
    this.profileResult = const Success(directorProfile),
  }) : _userId = signedInAs;

  Result<void> signInResult;
  Result<Profile> profileResult;

  /// Completes the next sign-in only when set and completed by the test.
  Completer<void>? signInGate;

  int signInCalls = 0;
  int signOutCalls = 0;

  String? _userId;
  final _changes = StreamController<String?>.broadcast();

  @override
  String? get currentUserId => _userId;

  @override
  Stream<String?> get userIdChanges => _changes.stream;

  @override
  Future<Result<void>> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    await signInGate?.future;
    if (signInResult is Success) {
      _setUser('$email-id');
    }
    return signInResult;
  }

  @override
  Future<Result<void>> signOut() async {
    signOutCalls++;
    _setUser(null);
    return const Success(null);
  }

  @override
  Future<Result<Profile>> currentProfile() async => _userId == null
      ? const Failed(Failure.notAuthenticated)
      : profileResult;

  void _setUser(String? userId) {
    _userId = userId;
    _changes.add(userId);
  }
}
