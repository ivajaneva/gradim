import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/services/photo_picker.dart';
import 'package:gradim/ui/core/photo_selection.dart';
import 'package:image_picker/image_picker.dart';

class _Picker implements PhotoPicker {
  ImageSource? source;
  Object? error;

  @override
  Future<Uint8List?> pick(ImageSource source) async {
    this.source = source;
    if (error case final problem?) throw problem;
    return null;
  }
}

void main() {
  final picker = _Picker();
  Future<void> choose(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => selectPhoto(context, picker),
              child: const Text('Choose'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gallery'));
    await tester.pumpAndSettle();
    expect(picker.source, ImageSource.gallery);
  }

  testWidgets('cancellation is silent', (tester) async {
    picker.error = null;
    await choose(tester);
    expect(find.byType(SnackBar), findsNothing);
  });
  for (final (error, message) in <(Object, String)>[
    (PlatformException(code: 'photo_access_denied'), 'device settings'),
    (const FormatException(), 'supported photo'),
    (StateError('read failed'), 'Could not prepare'),
  ]) {
    testWidgets('reports $message', (tester) async {
      picker.error = error;
      await choose(tester);
      expect(find.textContaining(message), findsOneWidget);
    });
  }
}
