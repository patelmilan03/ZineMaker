// A photo's picture with its look, worked out away from the UI thread.

import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/core/looks.dart';

Uint8List _applied(Uint8List px, int w, int h, LookSettings s) {
  applyLook(px, w, h, s);
  return px;
}

/// A new image; [img] stays the caller's. [enlarge] false works at the size it
/// has, for thumbnails.
Future<ui.Image> lookImage(ui.Image img, LookSettings s, {bool enlarge = true}) async {
  final look = s.look;
  if (look == null) return img.clone();
  final size = enlarge ? lookSize(look, img.width, img.height) : (w: img.width, h: img.height);
  ui.Image? scaled;
  if (size.w != img.width) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, size.w.toDouble(), size.h.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final picture = recorder.endRecording();
    scaled = await picture.toImage(size.w, size.h);
    picture.dispose();
  }
  final data = await (scaled ?? img).toByteData(format: ui.ImageByteFormat.rawRgba);
  scaled?.dispose();
  if (data == null) throw StateError('no pixels');
  final px = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  final w = size.w, h = size.h;
  final out = await Isolate.run(() => _applied(px, w, h, s));
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(out, w, h, ui.PixelFormat.rgba8888, done.complete);
  return done.future;
}
