// Test setup for print tests: the real print font (flutter test would
// otherwise draw every font as Ahem boxes) and the shared test photos.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:zinemaker/bench/golden_cases.dart';
import 'package:zinemaker/platform/images/images.dart';

bool _fontsLoaded = false;

Future<void> loadPrintFonts() async {
  if (_fontsLoaded) return;
  final loader = FontLoader('Courier Prime');
  for (final f in ['CourierPrime-Regular.ttf', 'CourierPrime-Bold.ttf']) {
    final bytes = File('assets/fonts/$f').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
  _fontsLoaded = true;
}

/// The four synthetic photos from shared/test-images/ (D14d), stored under
/// their file names as image ids, like the web harness.
Future<MemoryImageStore> testImageStore() async {
  final store = MemoryImageStore();
  for (final id in testImages) {
    final bytes = File('../shared/test-images/$id').readAsBytesSync();
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final w = frame.image.width, h = frame.image.height;
    frame.image.dispose();
    codec.dispose();
    await store.putImage(ImageRecord(id: id, zineId: 'golden', bytes: bytes, preview: bytes, w: w, h: h, pw: w, ph: h, createdAt: 0));
  }
  return store;
}
