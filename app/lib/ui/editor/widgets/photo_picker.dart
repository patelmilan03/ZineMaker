// Picking a photo: Android's photo picker through image_picker (no storage
// permission needed). Tests and integration tests swap [pickPhotoBytes].

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

Future<Uint8List?> _pickFromGallery() async {
  // Full resolution, untouched: the original is what prints (D3d, D15).
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
  return file?.readAsBytes();
}

/// Returns the picked file's bytes, or null when the picker was closed.
Future<Uint8List?> Function() pickPhotoBytes = _pickFromGallery;

@visibleForTesting
void resetPhotoPicker() => pickPhotoBytes = _pickFromGallery;
