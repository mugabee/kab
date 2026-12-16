import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';

/// A profile photo: small (about 100 KB) and the front camera.
Future<Uint8List?> pickProfilePhoto(BuildContext context) =>
    pickPhoto(context, maxSize: 512, quality: 80, frontCamera: true);

/// A photo of a document (ID, licence, car papers): sharp enough for an admin
/// to read the text, and the back camera.
Future<Uint8List?> pickDocumentPhoto(BuildContext context) =>
    pickPhoto(context, maxSize: 1600, quality: 85, frontCamera: false);

/// Asks "Take photo or choose from gallery?", then returns the photo as
/// JPEG bytes no larger than [maxSize] pixels, or null if the user cancelled.
Future<Uint8List?> pickPhoto(
  BuildContext context, {
  required double maxSize,
  required int quality,
  required bool frontCamera,
}) async {
  final l10n = context.l10n;
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: Text(l10n.takePhoto),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(l10n.chooseFromGallery),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null) return null;

  // Shrink the photo so it uploads quickly on mobile data.
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: maxSize,
    maxHeight: maxSize,
    imageQuality: quality,
    preferredCameraDevice: frontCamera ? CameraDevice.front : CameraDevice.rear,
  );
  return file?.readAsBytes();
}
