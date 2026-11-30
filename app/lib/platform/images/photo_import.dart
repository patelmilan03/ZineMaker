// Importing photos (ported from the demo's images.js importImageFile and
// importCanvas). The original file is stored untouched; a preview no longer
// than 1600 px is made for editing. Flutter's decoder applies EXIF
// orientation, so w/h are the photo as displayed. HEIC decodes through
// Android's own decoder on Android 9+ (D3d).

import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/core/config.dart';
import '../../domain/core/model.dart' show uid;
import '../../domain/print/print_units.dart';
import '../jpeg/jpeg_encoder.dart';
import 'images.dart';

class PhotoImportError implements Exception {
  const PhotoImportError(this.message);
  final String message;
  @override
  String toString() => message;
}

class PhotoImporter {
  PhotoImporter({this.encoder = const AndroidJpegEncoder(), int Function()? now})
      : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final JpegEncoder encoder;
  final int Function() _now;

  /// A photo file picked by the user.
  Future<ImageRecord> importBytes(Uint8List bytes, String zineId) async {
    final ui.Image full;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        full = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } catch (_) {
      throw const PhotoImportError('That file couldn’t be opened as a photo. Try a JPEG, PNG or HEIC.');
    }
    try {
      return await _record(bytes, full, zineId);
    } finally {
      full.dispose();
    }
  }

  /// A picture drawn by the app (the sample zines), stored as JPEG.
  Future<ImageRecord> importImage(ui.Image image, String zineId, {int quality = 90}) async {
    final original = await _jpeg(image, image.width, image.height, quality);
    return _record(original, image, zineId);
  }

  Future<ImageRecord> _record(Uint8List original, ui.Image full, String zineId) async {
    final size = previewSize(full.width, full.height);
    final preview = await _jpeg(full, size.pw, size.ph, (imageSettings.previewQuality * 100).round());
    return ImageRecord(
      id: uid('i'),
      zineId: zineId,
      bytes: original,
      preview: preview,
      w: full.width,
      h: full.height,
      pw: size.pw,
      ph: size.ph,
      createdAt: _now(),
    );
  }

  Future<Uint8List> _jpeg(ui.Image src, int w, int h, int quality) async {
    final rec = ui.PictureRecorder();
    final canvas = ui.Canvas(rec);
    // Photos may have transparency (PNG): flatten onto white like the web.
    canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    canvas.drawImageRect(
      src,
      ui.Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
    final pic = rec.endRecording();
    final img = await pic.toImage(w, h);
    pic.dispose();
    final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    img.dispose();
    final encoded = await encoder.encode(data!.buffer.asUint8List(), w, h, quality: quality);
    return encoded.bytes;
  }
}
