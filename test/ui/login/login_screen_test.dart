import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/ui/login/login_screen.dart';

import '../../fakes/fake_auth_repository.dart';

/// The sign-in screen with a fake repository instead of the real one.
Widget _screenWith(FakeAuthRepository auth) {
  return ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(auth)],
    child: const MaterialApp(home: LoginScreen()),
  );
}

Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'ana@gradim.test');
  await tester.enterText(find.byType(TextFormField).at(1), 'secret');
  await tester.tap(find.text('Sign in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty fields are not sent', (tester) async {
    final auth = FakeAuthRepository();
    await tester.pumpWidget(_screenWith(auth));

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your email.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(auth.signInCalls, 0);
  });

  testWidgets('wrong password and no connection show different messages',
      (tester) async {
    final auth = FakeAuthRepository(
      signInResult: const Failed(Failure.invalidCredentials),
    );
    await tester.pumpWidget(_screenWith(auth));

    await _signIn(tester);
    expect(find.text('Wrong email or password.'), findsOneWidget);

    auth.signInResult = const Failed(Failure.noConnection);
    await _signIn(tester);
    expect(find.text('Wrong email or password.'), findsNothing);
    expect(
      find.text('No connection to the server. Check the internet and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('the button shows progress while signing in', (tester) async {
    final auth = FakeAuthRepository(
      signInResult: const Failed(Failure.invalidCredentials),
    )..signInGate = Completer();
    await tester.pumpWidget(_screenWith(auth));

    await tester.enterText(find.byType(TextFormField).at(0), 'ana@gradim.test');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
    await tester.tap(find.text('Sign in'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);

    auth.signInGate!.complete();
    await tester.pumpAndSettle();

    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('the password can be shown and hidden', (tester) async {
    await tester.pumpWidget(_screenWith(FakeAuthRepository()));

    EditableText password() =>
        tester.widget<EditableText>(find.byType(EditableText).at(1));

    expect(password().obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(password().obscureText, isFalse);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(password().obscureText, isTrue);
  });
}
