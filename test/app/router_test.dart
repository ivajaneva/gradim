import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/gradim_app.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/room_type.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/room_type_repository.dart';
import 'package:gradim/ui/login/login_screen.dart';
import 'package:gradim/ui/projects/projects_screen.dart';
import 'package:gradim/ui/room_types/room_types_screen.dart';

import '../fakes/fake_auth_repository.dart';

class _FakeRoomTypeRepository implements RoomTypeRepository {
  @override
  Future<Result<List<RoomType>>> fetchAll() async => const Success([
        RoomType(id: '1', name: 'Kitchen', isCommon: false),
      ]);
}

/// The whole app with fake repositories.
Widget _appWith(FakeAuthRepository auth) {
  return ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(auth),
      roomTypeRepositoryProvider.overrideWithValue(_FakeRoomTypeRepository()),
    ],
    child: const GradimApp(),
  );
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'marko@gradim.test');
  await tester.enterText(find.byType(TextFormField).at(1), 'secret');
  await tester.tap(find.text('Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('not signed in: the sign-in screen is shown', (tester) async {
    await tester.pumpWidget(_appWith(FakeAuthRepository()));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ProjectsScreen), findsNothing);
  });

  testWidgets('sign-in opens Projects with the user\'s name', (tester) async {
    await tester.pumpWidget(_appWith(FakeAuthRepository()));
    await tester.pumpAndSettle();

    await _signIn(tester);

    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(find.text('Hello, Marko Jović'), findsOneWidget);
    expect(find.text('Director'), findsOneWidget);
  });

  testWidgets('a saved session opens Projects right away', (tester) async {
    await tester.pumpWidget(
      _appWith(FakeAuthRepository(signedInAs: 'director-id')),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ProjectsScreen), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('after sign-out no screen with data is left', (tester) async {
    final auth = FakeAuthRepository(signedInAs: 'director-id');
    await tester.pumpWidget(_appWith(auth));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Room types'));
    await tester.pumpAndSettle();
    expect(find.byType(RoomTypesScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(ProjectsScreen, skipOffstage: false), findsNothing);
    expect(find.byType(RoomTypesScreen, skipOffstage: false), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('an account without a profile is signed out with a message',
      (tester) async {
    final auth = FakeAuthRepository(
      profileResult: const Failed(Failure.notFound),
    );
    await tester.pumpWidget(_appWith(auth));
    await tester.pumpAndSettle();

    await _signIn(tester);

    expect(auth.signOutCalls, 1);
    expect(find.byType(ProjectsScreen, skipOffstage: false), findsNothing);
    expect(
      find.text('This account is not set up. Contact your director.'),
      findsOneWidget,
    );
  });

  testWidgets('a saved session without a profile is signed out on start',
      (tester) async {
    final auth = FakeAuthRepository(
      signedInAs: 'someone-id',
      profileResult: const Failed(Failure.notFound),
    );
    await tester.pumpWidget(_appWith(auth));
    await tester.pumpAndSettle();

    expect(auth.signOutCalls, 1);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(
      find.text('This account is not set up. Contact your director.'),
      findsOneWidget,
    );
  });
}
