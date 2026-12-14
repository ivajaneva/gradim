import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/gradim_app.dart';
import 'package:gradim/repositories/auth_repository.dart';

import 'fakes/fake_auth_repository.dart';

void main() {
  testWidgets('Gradim starts on the sign-in screen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        ],
        child: const GradimApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Gradim'), findsOneWidget);
    expect(find.byIcon(Icons.construction), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
