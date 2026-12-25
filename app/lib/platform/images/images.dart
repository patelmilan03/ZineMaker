// Photos for print, ported from web/src/images/{store,images}.ts (M4).
// Originals are stored untouched; export decodes the original at the size
// the slot needs, so huge photos never sit in memory at full size.
// Storage is behind ImageStore (as D14b on the web): in memory now; the
// app's photo files arrive with storage in M6. Importing photos and making
// editing previews also arrive in M6, with the editor that needs them.

import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/core/model.dart' show Photo;
import '../../domain/print/print_units.dart';
import '../render/render.dart';
import 'look_image.dart';

class ImageRecord {
  const ImageRecord({
    required this.id,
    required this.zineId,
    required this.bytes,
    required this.preview,
    required this.w,
    required this.h,
    required this.pw,
    required this.ph,
    required this.createdAt,
  });

  final String id;
  final String zineId;
  final Uint8List bytes; // original file, untouched
  final Uint8List preview; // 1600 px JPEG for editing
  final int w; // original size, as displayed (EXIF orientation applied)
  final int h;
  final int pw; // preview size
  final int ph;
  final int createdAt;
}

abstract interface class ImageStore {
  Future<ImageRecord?> getImage(String id);
  Future<void> putImage(ImageRecord rec);
  Future<void> deleteImage(String id);
}

class MemoryImageStore implements ImageStore {
  final _images = <String, ImageRecord>{};

  @override
  Future<ImageRecord?> getImage(String id) async => _images[id];

  @override
  Future<void> putImage(ImageRecord rec) async => _images[rec.id] = rec;

  @override
  Future<void> deleteImage(String id) async => _images.remove(id);
}

/// Decodes [bytes] at exactly [w] × [h] pixels.
Future<ui.Image> decodeScaled(Uint8List bytes, int w, int h) async {
  final codec = await ui.instantiateImageCodec(bytes, targetWidth: w, targetHeight: h);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

class PrintImages {
  PrintImages(this.store);

  final ImageStore store;

  /// Original dimensions.
  Future<({int w, int h})?> imageInfo(String id) async {
    final rec = await store.getImage(id);
    return rec == null ? null : (w: rec.w, h: rec.h);
  }

  /// Full-quality source for export, decoded at no more than the pixels the
  /// slot needs ([drawW] × [drawH] in device px at print DPI). Falls back to
  /// the preview rather than failing the whole export.
  Future<ImageSource?> loadPrintSource(String id, double drawW, double drawH) async {
    final rec = await store.getImage(id);
    if (rec == null) return null;
    final size = printDecodeSize(rec.w, rec.h, drawW, drawH);
    try {
      return ImageSource(await decodeScaled(rec.bytes, size.w, size.h), rec.w.toDouble(), rec.h.toDouble());
    } catch (_) {
      try {
        return ImageSource(await decodeScaled(rec.preview, rec.pw, rec.ph), rec.w.toDouble(), rec.h.toDouble());
      } catch (_) {
        return null;
      }
    }
  }

  /// [loadPrintSource] with the photo's look on it.
  Future<ImageSource?> loadPhoto(Photo photo, double drawW, double drawH) async {
    final src = await loadPrintSource(photo.imageId, drawW, drawH);
    if (src == null || photo.look.look == null) return src;
    try {
      return ImageSource(await lookImage(src.img, photo.look), src.w, src.h);
    } finally {
      src.img.dispose();
    }
  }
}
