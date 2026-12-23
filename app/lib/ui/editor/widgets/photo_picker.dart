// Picking photos: Android's photo picker through image_picker (no storage
// permission needed). Tests and integration tests swap these functions.

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

Future<Uint8List?> _pickFromGallery() async {
  // Full resolution, untouched: the original is what prints (D3d, D15).
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
  return file?.readAsBytes();
}

Future<List<Uint8List>> _pickSeveral(int limit) async {
  if (limit < 2) return [?await pickPhotoBytes()];
  final files = await ImagePicker().pickMultiImage(limit: limit, requestFullMetadata: false);
  // Android 12 and older may let people pick more than asked.
  return [for (final f in files.take(limit)) await f.readAsBytes()];
}

Future<Uint8List?> _takePhoto() async => (await ImagePicker().pickImage(source: ImageSource.camera, requestFullMetadata: false))?.readAsBytes();

/// Returns the picked file's bytes, or null when the picker was closed.
Future<Uint8List?> Function() pickPhotoBytes = _pickFromGallery;

/// Up to [limit] photos in the order they were tapped.
Future<List<Uint8List>> Function(int limit) pickPhotos = _pickSeveral;

/// A new photo from the camera app.
Future<Uint8List?> Function() takePhotoBytes = _takePhoto;

@visibleForTesting
void resetPhotoPicker() {
  pickPhotoBytes = _pickFromGallery;
  pickPhotos = _pickSeveral;
  takePhotoBytes = _takePhoto;
}
