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
import 'package:gradim/ui/task_details/task_details_screen.dart';
import 'package:image_picker/image_picker.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_photo_repository.dart';
import '../../fakes/fake_task_repository.dart';

class _Camera implements PhotoPicker {
  @override
  Future<Uint8List?> pick(ImageSource source) async =>
      source == ImageSource.camera ? Uint8List.fromList([1, 2, 3]) : null;
}

TaskDetail _detail(TaskStatus status) => TaskDetail(
  summary: TaskSummary(
    taskId: 't',
    projectId: 'p',
    projectPhaseId: 'phase',
    phaseName: 'Finishes',
    activity: 'Tiling',
    title: 'Bathroom – Tiling',
    scope: TaskScope.building,
    status: status,
    contractorName: 'Alex Lee',
    contractorTrade: 'Tiler',
    contractorPhone: '+386 123',
    agreedPrice: 96000.50,
    dueDate: DateTime(2026, 11, 14),
    isOverdue: false,
    apartmentLabels: const [],
  ),
  createdAt: DateTime(2026),
  completedAt: status == TaskStatus.completed ? DateTime(2026, 11, 10) : null,
  completionNote: status == TaskStatus.completed ? 'Verified' : null,
);

void main() {
  late FakeTaskRepository tasks;
  late FakePhotoRepository photos;
  final photo = Photo(
    id: 'a',
    taskId: 't',
    storagePath: 'path',
    createdAt: DateTime(2026),
  );
  var completed = false;
  var reported = false;
  setUp(() {
    completed = reported = false;
    tasks = FakeTaskRepository();
    tasks.details['t'] = Success(_detail(TaskStatus.notStarted));
    photos = FakePhotoRepository()..uploadResult = Success(photo);
  });
  Future<void> show(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(
            FakeAuthRepository(signedInAs: 'engineer'),
          ),
          taskRepositoryProvider.overrideWithValue(tasks),
          photoRepositoryProvider.overrideWithValue(photos),
          photoPickerProvider.overrideWithValue(_Camera()),
        ],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: TaskDetailsScreen(
            taskId: 't',
            onMarkComplete: () => completed = true,
            onReportDefect: () => reported = true,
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

  testWidgets('renders details and exposes both callbacks on a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await show(tester);
    for (final label in [
      'Bathroom',
      'Tiling · Finishes',
      'Not started',
      'Due: 14.11.2026',
      'Alex Lee',
      'Tiler',
      '+386 123',
      '96.000,50 RSD',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byTooltip('Call contractor'), findsOneWidget);
    await tap(tester, 'Mark complete');
    await tap(tester, 'Report defect');
    expect(completed && reported, isTrue);
  });

  testWidgets('shows loading, failure and retry', (tester) async {
    final gate = tasks.detailGate = Completer<void>();
    tasks.details.clear();
    await show(tester);
    expect(find.byType(LoadingState), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Task not found.'), findsOneWidget);
    tasks.details['t'] = Success(_detail(TaskStatus.inProgress));
    await tap(tester, 'Retry');
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
  });

  testWidgets(
    'blocks actions while starting, then shows the refreshed status',
    (tester) async {
      await show(tester);
      final gate = tasks.updateGate = Completer<void>();
      await tester.ensureVisible(find.text('Start'));
      await tester.tap(find.text('Start'));
      await tester.pump();
      expect(find.text('Starting…'), findsOneWidget);
      await tester.tap(find.text('Mark complete'));
      expect(completed, isFalse);
      tasks.details['t'] = Success(_detail(TaskStatus.inProgress));
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('In progress'), findsOneWidget);
      expect(tasks.updates.single.$2, TaskStatus.inProgress);
    },
  );

  testWidgets(
    'completed tasks show completion details and allow defect reporting',
    (tester) async {
      tasks.details['t'] = Success(_detail(TaskStatus.completed));
      await show(tester);
      expect(find.text('Completed on 10.11.2026'), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(find.text('Mark complete'), findsNothing);
      await tap(tester, 'Report defect');
      expect(reported, isTrue);
    },
  );

  testWidgets(
    'camera selection uploads and isolated URL failure can be retried',
    (tester) async {
      await show(tester);
      photos.photos['t'] = Success([photo]);
      photos.urls['path'] = const Failed(Failure.noPermission);
      await tester.tap(find.byTooltip('Add photo'));
      // The add button stays busy until the source sheet closes.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tap(tester, 'Camera');
      expect(photos.uploads.single.$3, [1, 2, 3]);
      expect(find.text('PHOTOS (1)'), findsOneWidget);
      expect(find.text('Not started'), findsOneWidget);
      await tester.tap(find.byTooltip('Retry photo'));
      await tester.pumpAndSettle();
      expect(photos.requests, hasLength(3));
    },
  );

  testWidgets('opens and closes the signed photo at full size', (tester) async {
    const url = 'https://gradim.test/photos/a.jpg?token=signed';
    photos.photos['t'] = Success([photo]);
    photos.urls['path'] = const Success(url);
    // Prime the thumbnail and full-size caches without external HTTP.
    for (final width in <int?>[320, null]) {
      final provider = ResizeImage.resizeIfNeeded(
        width,
        null,
        const NetworkImage(url),
      );
      final key = await provider.obtainKey(ImageConfiguration.empty);
      final image = await tester.runAsync(
        () => createTestImage(width: 8, height: 8, cache: false),
      );
      imageCache.putIfAbsent(
        key,
        () => OneFrameImageStreamCompleter(
          Future.value(ImageInfo(image: image!)),
        ),
      );
    }
    await show(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Image));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(
      tester
          .widget<Image>(
            find.descendant(
              of: find.byType(InteractiveViewer),
              matching: find.byType(Image),
            ),
          )
          .image,
      const NetworkImage(url),
    );
    await tester.tap(find.byType(CloseButton));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('a failed start keeps the task visible for retry', (
    tester,
  ) async {
    tasks.updateResult = const Failed(Failure.noConnection);
    await show(tester);
    await tap(tester, 'Start');
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
  });
}
