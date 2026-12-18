import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/photo_picker.dart';

Future<Uint8List?> selectPhoto(BuildContext context, PhotoPicker picker) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Camera'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Gallery'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;

  String message;
  try {
    return await picker.pick(source);
  } on PlatformException catch (error) {
    message = error.code.contains('denied') || error.code.contains('restricted')
        ? 'Allow access in device settings and try again.'
        : 'Could not open the camera or gallery. Try another source.';
  } on FormatException {
    message = 'Choose a supported photo that can be saved below 5 MiB.';
  } catch (_) {
    message = 'Could not prepare this photo. Try a different image.';
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
  return null;
}
