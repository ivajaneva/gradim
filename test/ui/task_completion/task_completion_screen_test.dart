import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/app/theme.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/photo.dart';
import 'package:gradim/models/task_detail.dart';
import 'package:gradim/models/task_summary.dart';
import 'package:gradim/repositories/auth_repository.dart';
import 'package:gradim/repositories/photo_repository.dart';
import 'package:gradim/repositories/task_repository.dart';
import 'package:gradim/services/photo_picker.dart';
import 'package:gradim/ui/core/loading_state.dart';
import 'package:gradim/ui/task_completion/task_completion_screen.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_photo_repository.dart';
import '../../fakes/fake_task_repository.dart';

class _Picker implements PhotoPicker {
  @override
  Future<Uint8List?> pick(ImageSource source) async =>
      source == ImageSource.gallery
      ? img.encodeJpg(img.Image(width: 8, height: 8))
      : null;
}

void main() {
  late FakeTaskRepository tasks;
  late FakePhotoRepository photos;
  late int completions;
  String? reported;
  final detail = TaskDetail(
    summary: TaskSummary(
      taskId: 't',
      projectId: 'p',
      projectPhaseId: 'phase',
      scope: TaskScope.building,
      activity: 'Paint',
      status: TaskStatus.inProgress,
      title: 'Entire building – Paint',
      isOverdue: false,
      apartmentLabels: const [],
    ),
    createdAt: DateTime.utc(2026),
  );
  final saved = Success(
    Photo(
      id: 'a',
      taskId: 't',
      storagePath: 'p/tasks/a.jpg',
      createdAt: DateTime.utc(2026),
    ),
  );

  setUp(() {
    tasks = FakeTaskRepository();
    tasks.details['t'] = Success(detail);
    photos = FakePhotoRepository()..uploadResult = saved;
    completions = 0;
    reported = null;
  });

  Future<void> show(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(signedInAs: 'engineer'),
          ),
          taskRepositoryProvider.overrideWithValue(tasks),
          photoRepositoryProvider.overrideWithValue(photos),
          photoPickerProvider.overrideWithValue(_Picker()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: TaskCompletionScreen(
            taskId: 't',
            onCompleted: () => completions++,
            onReportDefect: (id) => reported = id,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> pick(WidgetTester tester) async {
    await tap(tester, 'Add photo');
    await tap(tester, 'Gallery');
    expect(find.byType(Image), findsOneWidget);
    expect(photos.uploads, isEmpty);
  }

  testWidgets(
    'load failure offers retry and the task can be completed without extras',
    (tester) async {
      final gate = tasks.detailGate = Completer<void>();
      tasks.details.clear();
      await show(tester);
      expect(find.byType(LoadingState), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Task not found.'), findsOneWidget);
      tasks.details['t'] = Success(detail);
      await tap(tester, 'Retry');
      expect(find.text(detail.summary.title), findsOneWidget);
      expect(find.text('Is the work done correctly?'), findsOneWidget);
      await tap(tester, 'Yes');
      expect(completions, 1);
      expect(tasks.updates, [('t', TaskStatus.completed, null)]);
      expect(photos.uploads, isEmpty);
      expect(find.text('Yes'), findsNothing);
    },
  );

  testWidgets(
    'Have comments passes only the task ID without saving the draft',
    (tester) async {
      await show(tester);
      await pick(tester);
      await tester.enterText(find.byType(TextFormField), 'Fix grout');
      await tap(tester, 'Have comments');
      expect(reported, 't');
      expect(completions, 0);
      expect(tasks.updates, isEmpty);
      expect(photos.uploads, isEmpty);
    },
  );

  testWidgets('removing a local preview keeps the note and skips upload', (
    tester,
  ) async {
    await show(tester);
    await pick(tester);
    await tester.enterText(find.byType(TextFormField), ' Checked ');
    await tester.tap(find.byTooltip('Remove photo'));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    await tap(tester, 'Yes');
    expect(tasks.updates.single, ('t', TaskStatus.completed, 'Checked'));
    expect(photos.uploads, isEmpty);
    expect(completions, 1);
  });

  testWidgets(
    'upload failure retains preview and note, then retries both writes',
    (tester) async {
      await show(tester);
      await pick(tester);
      await tester.enterText(find.byType(TextFormField), 'Ready');
      photos.uploadResult = const Failed(Failure.noConnection);
      await tap(tester, 'Yes');
      expect(find.textContaining('Photo upload failed'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Ready'), findsOneWidget);
      expect(tasks.updates, isEmpty);
      expect(completions, 0);
      photos.uploadResult = saved;
      await tap(tester, 'Yes');
      expect(photos.uploads, hasLength(2));
      expect(tasks.updates.single, ('t', TaskStatus.completed, 'Ready'));
      expect(completions, 1);
    },
  );

  testWidgets('saved photo is clearly identified and not uploaded twice', (
    tester,
  ) async {
    await show(tester);
    await pick(tester);
    tasks.updateResult = const Failed(Failure.noConnection);
    await tap(tester, 'Yes');
    expect(find.textContaining('Photo saved'), findsOneWidget);
    expect(find.textContaining('Tap Yes to retry'), findsOneWidget);
    expect(find.byTooltip('Remove photo'), findsNothing);
    expect(find.text('Add photo'), findsNothing);
    expect(completions, 0);
    tasks.updateResult = const Success(null);
    await tap(tester, 'Yes');
    expect(tasks.updates, hasLength(2));
    expect(photos.uploads, hasLength(1));
    expect(completions, 1);
  });

  testWidgets('pending upload and completion block repeated actions', (
    tester,
  ) async {
    await show(tester);
    await pick(tester);
    final upload = photos.uploadGate = Completer<void>();
    final update = tasks.updateGate = Completer<void>();
    await tester.tap(find.text('Yes'));
    await tester.pump();
    expect(find.text('Uploading photo…'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    await tester.tap(find.text('Have comments'));
    expect(reported, isNull);
    expect(tasks.updates, isEmpty);
    upload.complete();
    await tester.pump();
    expect(find.text('Completing task…'), findsOneWidget);
    await tester.tap(find.text('Yes'));
    expect(completions, 0);
    update.complete();
    await tester.pumpAndSettle();
    expect(completions, 1);
    expect(photos.uploads, hasLength(1));
    expect(tasks.updates, hasLength(1));
  });
}
