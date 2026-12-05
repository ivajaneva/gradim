import 'dart:math';

import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

import 'local_supabase.dart';

const _seedCompanyId = '10000000-0000-0000-0000-000000000001';
const _seedPassword = 'Gradim123!';
final _random = Random.secure();

String randomUuid() {
  final bytes = List.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

class PhotoFixtures {
  PhotoFixtures(this.supabase) : _admin = supabase.adminClient();

  final LocalSupabase supabase;
  final SupabaseClient _admin;
  final _runId = randomUuid();
  final _foreignCompanyId = randomUuid();
  final _objects = <String, Map<String, bool>>{};
  final _cleanupSteps = <Future<void> Function()>[];

  final primary = randomUuid();
  final secondary = randomUuid();
  final restricted = randomUuid();
  final restrictedUpload = randomUuid();
  final foreign = randomUuid();
  String get alternateBucket => 'photo-test-$_runId';

  late final SupabaseClient director;
  late final SupabaseClient engineer;
  late final SupabaseClient otherEngineer;
  late final SupabaseClient foreignDirector;
  late final SupabaseClient foreignEngineer;
  late final SupabaseClient anonymous;

  String track(
    String path, {
    String bucket = photoBucket,
    bool mustBeAbsent = false,
  }) {
    _objects.putIfAbsent(bucket, () => {})[path] = mustBeAbsent;
    return path;
  }

  Future<SupabaseClient> _signIn(String email, String password) async {
    final client = await supabase.signIn(email, password);
    _cleanupSteps.add(() => client.auth.signOut(scope: SignOutScope.local));
    return client;
  }

  Future<SupabaseClient> _createForeignUser(String role) async {
    final id = randomUuid();
    final email = 'photo-$role-$_runId@gradim.test';
    final password = 'Photo-${randomUuid()}!';
    _cleanupSteps.add(() async {
      try {
        await _admin.auth.admin.deleteUser(id);
      } on AuthException catch (error) {
        if (error.statusCode != '404') rethrow;
      }
    });
    await supabase.createUser(id, email, password);
    await _admin.from('profile').insert({
      'id': id,
      'company_id': _foreignCompanyId,
      'full_name': email,
      'role': role,
    });
    return _signIn(email, password);
  }

  void _trackRow(String table, String id) {
    _cleanupSteps.add(() async {
      await _admin.from(table).delete().eq('id', id);
    });
  }

  Future<void> prepare() async {
    anonymous = supabase.anonymousClient();
    director = await _signIn('director@gradim.test', _seedPassword);
    engineer = await _signIn('engineer1@gradim.test', _seedPassword);
    otherEngineer = await _signIn('engineer2@gradim.test', _seedPassword);

    _trackRow('company', _foreignCompanyId);
    await _admin.from('company').insert({
      'id': _foreignCompanyId,
      'name': 'Photo test $_runId',
    });
    foreignDirector = await _createForeignUser('director');
    foreignEngineer = await _createForeignUser('engineer');

    // Each test project has its own paths, including a separate cover.jpg.
    for (final (name, id) in [
      ('primary', primary),
      ('secondary', secondary),
      ('restricted', restricted),
      ('restrictedUpload', restrictedUpload),
      ('foreign', foreign),
    ]) {
      _trackRow('project', id);
      await _admin.from('project').insert({
        'id': id,
        'company_id': id == foreign ? _foreignCompanyId : _seedCompanyId,
        'name': 'Photo test $_runId $name',
        'type': 'house',
      });
    }

    await _admin.from('project_member').insert([
      for (final (project, member) in [
        (primary, engineer),
        (secondary, otherEngineer),
        (restricted, engineer),
        (restrictedUpload, engineer),
        (foreign, foreignEngineer),
        // Cross-company memberships must not grant access.
        (restricted, foreignDirector),
        (restricted, foreignEngineer),
        (restrictedUpload, foreignDirector),
        (restrictedUpload, foreignEngineer),
      ])
        {'project_id': project, 'profile_id': member.auth.currentUser!.id},
    ]);

    await _admin.storage.createBucket(alternateBucket);
    _cleanupSteps.add(() async {
      await _admin.storage.deleteBucket(alternateBucket);
    });
  }

  Future<void> _cleanObjects(String bucket, Map<String, bool> paths) async {
    final removed = await _admin.storage
        .from(bucket)
        .remove(paths.keys.toList());
    // RLS also hides files that were incorrectly created at these paths.
    final unexpected = removed
        .map((file) => file.name)
        .where((name) => paths[name] == true);
    expect(unexpected, isEmpty, reason: 'Najdene so nepričakovane datoteke.');
  }

  Future<void> cleanup() async {
    final errors = <Object>[];
    final steps = [
      for (final entry in _objects.entries)
        () => _cleanObjects(entry.key, entry.value),
      ..._cleanupSteps.reversed,
      supabase.close,
    ];
    for (final step in steps) {
      try {
        await step();
      } catch (error) {
        errors.add(error);
      }
    }
    expect(errors, isEmpty, reason: 'Čiščenje testnih podatkov ni uspelo.');
  }
}
