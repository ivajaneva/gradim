import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gradim/services/photo_picker.dart';
import 'package:image/image.dart' as img;

void main() {
  for (final (width, height, w, h) in [
    (2400, 120, 1920, 96),
    (120, 2400, 96, 1920),
    (90, 60, 90, 60),
  ]) {
    test('encodes a ${width}x$height PNG as a bounded JPEG', () {
      final original = img.Image(width: width, height: height);
      final result = preparePhoto(img.encodePng(original));
      expect(result.take(2), [255, 216]);
      expect(result.length, lessThan(5 * 1024 * 1024));
      final decoded = img.decodeJpg(result)!;
      expect((decoded.width, decoded.height), (w, h));
    });
  }
  test('applies camera orientation before dropping metadata', () {
    final original = img.Image(width: 60, height: 30);
    original.exif.imageIfd.orientation = 6;
    final result = img.decodeJpg(preparePhoto(img.encodeJpg(original)))!;
    expect((result.width, result.height), (30, 60));
    expect(result.exif.imageIfd.orientation, isNull);
  });
  test('rejects unsupported content', () {
    expect(
      () => preparePhoto(Uint8List.fromList([1, 2, 3, 4])),
      throwsFormatException,
    );
  });
}
