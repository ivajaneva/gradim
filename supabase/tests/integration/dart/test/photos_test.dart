import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:supabase/supabase.dart';
import 'package:test/test.dart';

import 'local_supabase.dart';
import 'photo_fixtures.dart';

const maxPhotoSize = 5 * 1024 * 1024;
const photoKinds = {
  'cover': 'naslovna fotografija',
  'tasks': 'fotografija naloge',
  'defects': 'fotografija napake',
};
const deniedStatuses = [400, 401, 403, 404];

StorageFileApi photos(SupabaseClient client) =>
    client.storage.from(photoBucket);

Future<StorageException?> storageError(
  Future<Object?> Function() action,
) async {
  try {
    await action();
    return null;
  } on StorageException catch (error) {
    return error;
  }
}

void expectDenied(
  int? status,
  String reason, [
  List<int> statuses = deniedStatuses,
]) {
  expect(status, isIn(statuses), reason: reason);
}

int? storageStatus(StorageException? error) =>
    int.tryParse('${error?.statusCode}');

Future<void> expectAbsent(StorageFileApi observer, String path) async {
  final error = await storageError(() => observer.download(path));
  final status = storageStatus(error);
  final notFound = RegExp(
    r'no.?such.?key|not.?found|does not exist',
    caseSensitive: false,
  );
  expect(
    status == 404 ||
        (status == 400 &&
            notFound.hasMatch('${error?.error} ${error?.message}')),
    isTrue,
    reason: 'Datoteka $path mora manjkati.',
  );
}

Uint8List jpegAtSize(Uint8List jpeg, int size) {
  final bytes = BytesBuilder(copy: false)
    ..add(Uint8List.sublistView(jpeg, 0, 2));
  var remaining = size - jpeg.length;
  // APP15 segments keep the JPEG valid while reaching the exact size limit.
  while (remaining > 0) {
    var length = min(remaining, 65537);
    if (remaining > length && remaining - length < 4) length -= 4;
    expect(
      length,
      greaterThanOrEqualTo(4),
      reason: 'Segment JPEG je prekratek.',
    );
    final segment = ByteData(length)
      ..setUint16(0, 0xffef)
      ..setUint16(2, length - 2);
    bytes.add(segment.buffer.asUint8List());
    remaining -= length;
  }
  bytes.add(Uint8List.sublistView(jpeg, 2));
  return bytes.takeBytes();
}

void main() {
  group('Lokalna shramba fotografij', () {
    late PhotoFixtures fixtures;
    late Uint8List original;
    late Uint8List replacement;

    setUpAll(() async {
      fixtures = PhotoFixtures(LocalSupabase());
      addTearDown(fixtures.cleanup);
      original = await File('../fixtures/original.jpg').readAsBytes();
      replacement = await File('../fixtures/replacement.jpg').readAsBytes();
      await fixtures.prepare();
    });

    String photoPath(
      String project,
      String kind, {
      String bucket = photoBucket,
      bool mustBeAbsent = false,
    }) {
      final relative = kind == 'cover'
          ? 'cover.jpg'
          : '$kind/${randomUuid()}.jpg';
      return fixtures.track(
        '$project/$relative',
        bucket: bucket,
        mustBeAbsent: mustBeAbsent,
      );
    }

    Future<void> checkCrud(
      StorageFileApi actor,
      StorageFileApi observer,
      String path,
    ) async {
      await actor.uploadBinary(path, original, fileOptions: jpegOptions);
      expect(await actor.download(path), orderedEquals(original));
      await actor.updateBinary(path, replacement, fileOptions: jpegOptions);
      expect(await observer.download(path), orderedEquals(replacement));
      final removed = await actor.remove([path]);
      expect(removed.map((file) => file.name), [path]);
      await expectAbsent(observer, path);
    }

    Future<void> checkDeniedChanges(
      StorageFileApi actor,
      StorageFileApi observer,
      String path,
    ) async {
      final update = await storageError(
        () => actor.updateBinary(path, replacement, fileOptions: jpegOptions),
      );
      expect(
        await observer.download(path),
        orderedEquals(original),
        reason: 'Zavrnjena zamenjava ohrani vsebino.',
      );
      expectDenied(storageStatus(update), 'Zamenjava mora biti zavrnjena.');

      List<FileObject>? removed;
      final deletion = await storageError(
        () async => removed = await actor.remove([path]),
      );
      expect(
        await observer.download(path),
        orderedEquals(original),
        reason: 'Zavrnjeno brisanje ohrani vsebino.',
      );
      if (deletion == null) {
        expect(
          removed,
          isEmpty,
          reason: 'Brisanje ne sme vrniti odstranjene datoteke.',
        );
      } else {
        expectDenied(storageStatus(deletion), 'Brisanje mora biti zavrnjeno.');
      }
    }

    final disallowed = <String, SupabaseClient Function()>{
      'inženir z drugega projekta': () => fixtures.otherEngineer,
      'direktor drugega podjetja': () => fixtures.foreignDirector,
      'inženir drugega podjetja': () => fixtures.foreignEngineer,
      'neprijavljen uporabnik': () => fixtures.anonymous,
    };

    for (final MapEntry(key: kind, value: label) in photoKinds.entries) {
      test('Direktor izvede vse operacije: $label', () async {
        await checkCrud(
          photos(fixtures.director),
          photos(fixtures.otherEngineer),
          photoPath(fixtures.secondary, kind),
        );
      });

      group('Dostop zunaj dovoljenega projekta je zavrnjen: $label', () {
        late String existing;

        setUpAll(() async {
          existing = photoPath(fixtures.restricted, kind);
          await photos(fixtures.director)
              .uploadBinary(existing, original, fileOptions: jpegOptions);
        });

        test('Direktor lahko pripravi in prebere fotografijo za preverjanje dostopa', () async {
          expect(
            await photos(fixtures.director).download(existing),
            orderedEquals(original),
          );
        });

        for (final MapEntry(key: actorLabel, value: actor)
            in disallowed.entries) {
          test('Zavrnjeno nalaganje: $actorLabel', () async {
            final path = photoPath(
              fixtures.restrictedUpload,
              kind,
              mustBeAbsent: true,
            );
            final error = await storageError(
              () =>
                  photos(actor())
                      .uploadBinary(path, original, fileOptions: jpegOptions),
            );
            await expectAbsent(photos(fixtures.director), path);
            expectDenied(
              storageStatus(error),
              'Nalaganje mora biti zavrnjeno.',
            );
          });

          test(
            'Zavrnjeno branje, spreminjanje in brisanje: $actorLabel',
            () async {
              final client = photos(actor());
              final error = await storageError(() => client.download(existing));
              expectDenied(storageStatus(error), 'Branje mora biti zavrnjeno.');
              await checkDeniedChanges(
                client,
                photos(fixtures.director),
                existing,
              );
            },
          );
        }
      });
    }

    for (final kind in ['tasks', 'defects']) {
      test(
        'Inženir izvede vse operacije na svojem projektu: ${photoKinds[kind]}',
        () async {
          await checkCrud(
            photos(fixtures.engineer),
            photos(fixtures.director),
            photoPath(fixtures.primary, kind),
          );
        },
      );
    }

    test(
      'Član projekta bere naslovno fotografijo, spreminja pa jo direktor',
      () async {
        final director = photos(fixtures.director);
        final engineer = photos(fixtures.engineer);
        final path = photoPath(fixtures.primary, 'cover');
        final upload = await storageError(
          () => engineer.uploadBinary(path, original, fileOptions: jpegOptions),
        );
        await expectAbsent(director, path);
        expectDenied(
          storageStatus(upload),
          'Član ne sme naložiti naslovne fotografije.',
        );
        await director.uploadBinary(path, original, fileOptions: jpegOptions);
        expect(await engineer.download(path), orderedEquals(original));
        final link = await fixtures.supabase.downloadLink(
          await engineer.createSignedUrl(path, 60),
        );
        expect(link.statusCode, 200);
        expect(link.bodyBytes, orderedEquals(original));
        await checkDeniedChanges(engineer, director, path);
      },
    );

    test(
      'Uporabnika drugega podjetja imata ustrezne pravice na svojem projektu',
      () async {
        final director = photos(fixtures.director);
        final foreignDirector = photos(fixtures.foreignDirector);
        final foreignEngineer = photos(fixtures.foreignEngineer);
        final cover = photoPath(fixtures.foreign, 'cover');
        await checkCrud(foreignDirector, foreignEngineer, cover);
        await checkCrud(
          foreignEngineer,
          foreignDirector,
          photoPath(fixtures.foreign, 'tasks'),
        );
        await foreignDirector.uploadBinary(
          cover,
          original,
          fileOptions: jpegOptions,
        );
        final error = await storageError(() => director.download(cover));
        expectDenied(
          storageStatus(error),
          'Direktor ne sme brati v drugem podjetju.',
        );
        await checkDeniedChanges(director, foreignDirector, cover);
      },
    );

    group('Neveljavne oblike poti in neobstoječ projekt so zavrnjeni', () {
      test('Veljavna pot do obstoječega projekta deluje', () async {
        final director = photos(fixtures.director);
        final path = photoPath(fixtures.primary, 'tasks');
        await director.uploadBinary(path, original, fileOptions: jpegOptions);
        expect(await director.download(path), orderedEquals(original));
      });

      final id = randomUuid();
      final invalid = <String, String Function(String)>{
        'Neveljaven UUID projekta': (_) =>
            '${randomUuid().replaceAll('-', '')}/cover.jpg',
        'Neveljaven UUID fotografije': (project) => '$project/tasks/${id}x.jpg',
        'Neobstoječ projekt': (_) => '${randomUuid()}/cover.jpg',
        'Neznana kategorija': (project) => '$project/avatars/$id.jpg',
        'Odvečna mapa': (project) => '$project/defects/nested/$id.jpg',
        'Napačna končnica': (project) => '$project/tasks/$id.png',
        'Napačno ime naslovne slike': (project) => '$project/cover-$id.jpg',
      };
      for (final MapEntry(key: label, value: invalidPath) in invalid.entries) {
        test(label, () async {
          final director = photos(fixtures.director);
          final path = fixtures.track(
            invalidPath(fixtures.primary),
            mustBeAbsent: true,
          );
          final upload = await storageError(
            () =>
                director.uploadBinary(path, original, fileOptions: jpegOptions),
          );
          expectDenied(
            storageStatus(upload),
            'Neveljavna pot mora biti zavrnjena.',
          );
          final update = await storageError(
            () => director.updateBinary(
              path,
              replacement,
              fileOptions: jpegOptions,
            ),
          );
          expectDenied(
            storageStatus(update),
            'Zamenjava na neveljavni poti mora biti zavrnjena.',
          );
        });
      }
    });

    test('Natančno 5 MiB je dovoljeno, dodatni bajt je zavrnjen', () async {
      final director = photos(fixtures.director);
      final allowedPath = photoPath(fixtures.primary, 'tasks');
      final rejectedPath = photoPath(
        fixtures.primary,
        'tasks',
        mustBeAbsent: true,
      );
      final allowed = jpegAtSize(original, maxPhotoSize);
      final tooLarge = jpegAtSize(original, maxPhotoSize + 1);
      expect(allowed.length, maxPhotoSize);
      expect(tooLarge.length, maxPhotoSize + 1);

      final accepted = await fixtures.supabase.sendPhoto(
        fixtures.engineer,
        allowedPath,
        allowed,
      );
      expect(
        accepted.statusCode,
        isIn([200, 201]),
        reason: 'Nalaganje natanko 5 MiB.',
      );
      expect(await director.download(allowedPath), orderedEquals(allowed));
      final upload = await fixtures.supabase.sendPhoto(
        fixtures.engineer,
        rejectedPath,
        tooLarge,
      );
      await expectAbsent(director, rejectedPath);
      expectDenied(
        upload.statusCode,
        'Preveliko nalaganje mora biti zavrnjeno.',
        [400, 413],
      );
      final update = await fixtures.supabase.sendPhoto(
        fixtures.engineer,
        allowedPath,
        tooLarge,
        method: 'PUT',
      );
      expect(await director.download(allowedPath), orderedEquals(allowed));
      expectDenied(
        update.statusCode,
        'Prevelika zamenjava mora biti zavrnjena.',
        [400, 413],
      );
    });

    test('Shramba zavrne nedovoljene tipe MIME', () async {
      final director = photos(fixtures.director);
      for (final (contentType, body) in [
        ('text/plain', utf8.encode('Testno besedilo')),
        ('image/png', original),
        ('application/octet-stream', original),
      ]) {
        final path = photoPath(fixtures.primary, 'defects', mustBeAbsent: true);
        final upload = await fixtures.supabase.sendPhoto(
          fixtures.engineer,
          path,
          body,
          contentType: contentType,
        );
        await expectAbsent(director, path);
        expectDenied(
          upload.statusCode,
          'Vrsta $contentType mora biti zavrnjena.',
          [400, 415],
        );
      }
    });

    test('Podpisane povezave za branje upoštevajo pravico SELECT', () async {
      final director = photos(fixtures.director);
      final engineer = photos(fixtures.engineer);
      final own = photoPath(fixtures.primary, 'tasks');
      final other = photoPath(fixtures.secondary, 'defects');
      await director.uploadBinary(own, original, fileOptions: jpegOptions);
      await director.uploadBinary(other, replacement, fileOptions: jpegOptions);
      final public = await fixtures.supabase.downloadLink(
        director.getPublicUrl(own),
      );
      expectDenied(
        public.statusCode,
        'Javna povezava do zasebne fotografije ni dovoljena.',
      );

      for (final (actor, path, bytes) in [
        (engineer, own, original),
        (director, other, replacement),
      ]) {
        final link = await fixtures.supabase.downloadLink(
          await actor.createSignedUrl(path, 60),
        );
        expect(link.statusCode, 200);
        expect(link.bodyBytes, orderedEquals(bytes));
      }

      for (final actor in disallowed.values) {
        final error = await storageError(
          () => photos(actor()).createSignedUrl(own, 60),
        );
        expectDenied(
          storageStatus(error),
          'Brez SELECT ni podpisane povezave.',
        );
      }

      final batch = await engineer.createSignedUrlsResult([own, other], 60);
      final ownLink = batch.singleWhere((item) => item.path == own);
      final deniedLink = batch.singleWhere((item) => item.path == other);
      expect(ownLink, isA<SignedUrlSuccess>());
      expect(deniedLink, isA<SignedUrlFailure>());
      expect((deniedLink as SignedUrlFailure).error, isNotEmpty);
      final signed = await fixtures.supabase.downloadLink(
        (ownLink as SignedUrlSuccess).signedUrl,
      );
      expect(signed.statusCode, 200);
      expect(signed.bodyBytes, orderedEquals(original));
      expect(await director.download(own), orderedEquals(original));
      expect(await director.download(other), orderedEquals(replacement));
    });

    test(
      'Podpisano nalaganje je zavrnjeno tudi uporabniku s pravico pisanja',
      () async {
        final director = photos(fixtures.director);
        final engineer = photos(fixtures.engineer);
        final fresh = photoPath(fixtures.primary, 'tasks', mustBeAbsent: true);
        final existing = photoPath(fixtures.primary, 'defects');
        await engineer.uploadBinary(
          existing,
          original,
          fileOptions: jpegOptions,
        );

        for (final actor in [director, engineer]) {
          final upload = await storageError(
            () => actor.createSignedUploadUrl(fresh),
          );
          await expectAbsent(director, fresh);
          expectDenied(
            storageStatus(upload),
            'Podpisano nalaganje mora biti zavrnjeno.',
          );
          final upsert = await storageError(
            () => actor.createSignedUploadUrl(existing, upsert: true),
          );
          expect(await director.download(existing), orderedEquals(original));
          expectDenied(
            storageStatus(upsert),
            'Podpisana zamenjava mora biti zavrnjena.',
          );
        }
      },
    );

    test(
      'Zamenjava vsebine deluje, preimenovanje in premikanje pa sta zavrnjena',
      () async {
        final director = photos(fixtures.director);
        final engineer = photos(fixtures.engineer);
        final source = photoPath(fixtures.primary, 'tasks');
        await engineer.uploadBinary(source, original, fileOptions: jpegOptions);
        await engineer.updateBinary(
          source,
          replacement,
          fileOptions: jpegOptions,
        );

        for (final (actor, project, kind, bucket) in [
          (director, fixtures.primary, 'tasks', photoBucket),
          (engineer, fixtures.primary, 'defects', photoBucket),
          (director, fixtures.secondary, 'tasks', photoBucket),
          (director, fixtures.primary, 'tasks', fixtures.alternateBucket),
        ]) {
          final destination = photoPath(
            project,
            kind,
            bucket: bucket,
            mustBeAbsent: true,
          );
          final error = await storageError(
            () => actor.move(source, destination, destinationBucket: bucket),
          );
          expect(await director.download(source), orderedEquals(replacement));
          if (bucket == photoBucket) await expectAbsent(director, destination);
          expectDenied(
            storageStatus(error),
            'Preimenovanje ali premik mora biti zavrnjen.',
          );
        }
      },
    );
  });
}
