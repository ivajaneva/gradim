import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/repositories/defect_repository.dart';
import 'package:gradim/services/photo_picker.dart';
import 'package:gradim/ui/defect_details/defect_details_screen.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../fakes/fake_defect_repository.dart';

class _Picker implements PhotoPicker {
  @override
  Future<Uint8List?> pick(ImageSource source) async =>
      img.encodeJpg(img.Image(width: 8, height: 8));
}

void main() {
  late FakeDefectRepository defects;

  setUp(() {
    defects = FakeDefectRepository();
    defects.details['defect-1'] = Success(
      testDetail(
        events: [
          DefectEvent(
            id: 'e1',
            newStatus: DefectStatus.open,
            entry: 'Defect reported.',
            authorName: 'Ana Stanković',
            createdAt: DateTime(2026, 12, 7, 15, 58),
          ),
          DefectEvent(
            id: 'e2',
            entry: 'Comes on Tuesday',
            createdAt: DateTime(2026, 12, 8, 8, 10),
          ),
        ],
      ),
    );
  });

  Future<void> pump(WidgetTester tester, {String? projectId}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          defectRepositoryProvider.overrideWithValue(defects),
          photoPickerProvider.overrideWithValue(_Picker()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: DefectDetailsScreen(defectId: 'defect-1', projectId: projectId),
        ),
      ),
    );
    // Network images never load in tests.
    await tester.pump();
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('shows the defect, its status, contractor and history', (
    tester,
  ) async {
    await pump(tester);

    expect(find.text('GR-001'), findsOneWidget);
    expect(find.text('Cracked tile · Apt 12'), findsOneWidget);
    expect(find.text('Open'), findsWidgets);
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('No due date'), findsOneWidget);
    expect(find.text('Reported'), findsOneWidget);
    expect(find.text('Jovan Petrović'), findsOneWidget);
    expect(find.text('Responsible · Tiler'), findsOneWidget);
    expect(find.byTooltip('Call contractor'), findsOneWidget);
    expect(find.text('Defect reported.'), findsOneWidget);
    expect(find.text('Ana Stanković · 7.12.2026 15:58'), findsOneWidget);
    expect(find.text('Comes on Tuesday'), findsOneWidget);
    expect(find.text('Mark reported'), findsOneWidget);
  });

  testWidgets('the main button moves the defect to the next step', (
    tester,
  ) async {
    await pump(tester);

    defects.details['defect-1'] = Success(
      testDetail(summary: testDefect(status: DefectStatus.reported)),
    );
    await tap(tester, find.text('Mark reported'));

    expect(defects.statusChanges.single.$3, DefectStatus.reported);
    expect(find.text('Mark in repair'), findsOneWidget);
  });

  testWidgets('a change by someone else is explained', (tester) async {
    defects.statusResult = const Failed(Failure.conflict);
    await pump(tester);

    await tap(tester, find.text('Mark reported'));

    expect(
      find.text('Someone else changed this defect. It is shown as it is now.'),
      findsOneWidget,
    );
  });

  testWidgets('a resolved defect only takes notes and photos', (tester) async {
    defects.details['defect-1'] = Success(
      testDetail(summary: testDefect(status: DefectStatus.resolved)),
    );
    await pump(tester);

    expect(find.textContaining('Mark '), findsNothing);
    expect(find.text('Photo'), findsOneWidget);
    expect(find.text('Note'), findsOneWidget);
  });

  testWidgets('a note is written in a dialog', (tester) async {
    await pump(tester);

    await tap(tester, find.text('Note'));
    await tester.enterText(find.byType(TextField), 'Comes on Monday');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(defects.entries.single.$3, 'Comes on Monday');
  });

  testWidgets('a repair photo is added from the gallery', (tester) async {
    await pump(tester);

    await tap(tester, find.text('Photo'));
    await tap(tester, find.text('Gallery'));

    expect(defects.entries.single.$4, isNotNull);
  });

  testWidgets('a defect of another project is not shown', (tester) async {
    await pump(tester, projectId: 'other');

    expect(find.text('Defect not found.'), findsOneWidget);
    expect(find.text('Mark reported'), findsNothing);
  });
}
