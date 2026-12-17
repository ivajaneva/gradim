import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

final photoPickerProvider = Provider((ref) => PhotoPicker());

class PhotoPicker {
  Future<Uint8List?> pick(ImageSource source) async {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1920,
      maxHeight: 1920,
      requestFullMetadata: false,
    );
    if (file == null) return null;
    return compute(preparePhoto, await file.readAsBytes());
  }
}

/// Picker resize hints are platform dependent. Always encode the final JPEG.
Uint8List preparePhoto(Uint8List bytes) {
  final decoded = img.decodeImage(bytes, frame: 0);
  if (decoded == null) throw const FormatException('Unsupported image');
  var image = img.bakeOrientation(decoded);
  image.exif = img.ExifData();
  image.iccProfile = null;
  if (image.width > 1920 || image.height > 1920) {
    image = image.width >= image.height
        ? img.copyResize(image, width: 1920)
        : img.copyResize(image, height: 1920);
  }
  final jpeg = img.encodeJpg(image, quality: 80);
  if (jpeg.length >= 5 * 1024 * 1024) {
    throw const FormatException('Image too large');
  }
  return jpeg;
}
