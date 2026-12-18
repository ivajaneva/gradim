import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/core/result/failure.dart';
import 'package:gradim/core/result/result.dart';
import 'package:gradim/models/defect.dart';
import 'package:gradim/repositories/defect_repository.dart';
import 'package:gradim/ui/defect_details/defect_details_view_model.dart';
import 'package:gradim/ui/defects/defects_view_model.dart';

import '../../fakes/fake_defect_repository.dart';

void main() {
  late FakeDefectRepository defects;

  setUp(() {
    defects = FakeDefectRepository();
    defects.details['defect-1'] = Success(testDetail());
  });

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [defectRepositoryProvider.overrideWithValue(defects)],
    );
    addTearDown(container.dispose);
    return container;
  }

  Future<DefectDetailsViewModel> load(ProviderContainer c) async {
    final provider = defectDetailsViewModelProvider('defect-1');
    c.listen(provider, (_, _) {});
    await c.read(provider.future);
    return c.read(provider.notifier);
  }

  DefectDetailsState read(ProviderContainer c) =>
      (c.read(defectDetailsViewModelProvider('defect-1')).requireValue
              as Success<DefectDetailsState>)
          .value;

  test('the next step follows the four statuses', () {
    expect(nextStatus(DefectStatus.open), DefectStatus.reported);
    expect(nextStatus(DefectStatus.reported), DefectStatus.inRepair);
    expect(nextStatus(DefectStatus.inRepair), DefectStatus.resolved);
    expect(nextStatus(DefectStatus.resolved), isNull);
  });

  test('advance sends the status the user saw and reloads', () async {
    final c = container();
    final vm = await load(c);
    // The defect lists are refreshed after a change.
    c.listen(defectsViewModelProvider(null), (_, _) {});
    await c.read(defectsViewModelProvider(null).future);

    defects.details['defect-1'] = Success(
      testDetail(summary: testDefect(status: DefectStatus.reported)),
    );
    expect(await vm.advance(), isA<Success<void>>());

    expect(defects.statusChanges.single, (
      'defect-1',
      DefectStatus.open,
      DefectStatus.reported,
      null,
    ));
    expect(read(c).detail.summary.status, DefectStatus.reported);
    expect(read(c).failure, isNull);
    await c.read(defectsViewModelProvider(null).future);
    expect(defects.fetchRequests, [null, null]);
  });

  test('a change by someone else shows the defect as it is now', () async {
    final c = container();
    final vm = await load(c);
    defects.statusResult = const Failed(Failure.conflict);
    defects.details['defect-1'] = Success(
      testDetail(summary: testDefect(status: DefectStatus.inRepair)),
    );

    expect(await vm.advance(), isA<Failed<void>>());

    expect(read(c).detail.summary.status, DefectStatus.inRepair);
    expect(read(c).failure, Failure.conflict);
  });

  test('a failed change keeps the defect and says why', () async {
    final c = container();
    final vm = await load(c);
    defects.statusResult = const Failed(Failure.noConnection);

    await vm.advance();

    expect(read(c).detail.summary.status, DefectStatus.open);
    expect(read(c).failure, Failure.noConnection);
    expect(defects.detailRequests, ['defect-1']);
  });

  test('nothing else can be sent while a change is saved', () async {
    final c = container();
    final vm = await load(c);
    final gate = defects.statusGate = Completer();

    final saving = vm.advance();
    expect(read(c).isSaving, isTrue);
    expect(await vm.addNote('Note'), isA<Failed<void>>());
    gate.complete();
    await saving;

    expect(defects.entries, isEmpty);
    expect(read(c).isSaving, isFalse);
  });

  test('a resolved defect has no next step', () async {
    defects.details['defect-1'] = Success(
      testDetail(summary: testDefect(status: DefectStatus.resolved)),
    );
    final vm = await load(container());
    expect(await vm.advance(), isA<Failed<void>>());
    expect(defects.statusChanges, isEmpty);
  });

  test('notes are trimmed, empty notes are not sent', () async {
    final vm = await load(container());

    expect(await vm.addNote('   '), isA<Failed<void>>());
    await vm.addNote('  Comes on Tuesday ');

    final (project, defect, note, photo, _) = defects.entries.single;
    expect(
      (project, defect, note, photo),
      ('project-a', 'defect-1', 'Comes on Tuesday', null),
    );
  });

  test(
    'a retry of the same photo reuses its id, another photo does not',
    () async {
      final c = container();
      final vm = await load(c);
      final a = Uint8List.fromList([1, 2, 3]);
      final b = Uint8List.fromList([4, 5, 6]);

      defects.entryResult = const Failed(Failure.noConnection);
      await vm.addPhoto(a);
      await vm.addPhoto(Uint8List.fromList([1, 2, 3]));
      // Another photo after a failure must not replace the first one.
      await vm.addPhoto(b);
      defects.entryResult = const Success(null);
      await vm.addPhoto(b);
      await vm.addPhoto(b);

      final ids = defects.entries.map((e) => e.$5).toList();
      expect(ids[1], ids[0]);
      expect(ids[2], isNot(ids[1]));
      expect(ids[3], ids[2]);
      // After a success the same photo is a new entry.
      expect(ids[4], isNot(ids[3]));
    },
  );

  test(
    'a retry of the same note reuses its id, another note does not',
    () async {
      final c = container();
      final vm = await load(c);

      defects.entryResult = const Failed(Failure.noConnection);
      await vm.addNote('Comes on Tuesday');
      await vm.addNote(' Comes on Tuesday ');
      await vm.addNote('Comes on Monday');

      final ids = defects.entries.map((e) => e.$5).toList();
      expect(ids[1], ids[0]);
      expect(ids[2], isNot(ids[1]));
    },
  );

  test('a missing defect is a failure', () async {
    final c = container();
    final provider = defectDetailsViewModelProvider('other');
    c.listen(provider, (_, _) {});
    expect(
      (await c.read(provider.future) as Failed<DefectDetailsState>).failure,
      Failure.notFound,
    );
  });
}
