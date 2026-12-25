// Editing previews (1600 px) decoded once and kept for the renderer, like the
// demo's peekPreview/loadPreview. Renderers ask synchronously with [peek]; a
// miss starts a load and listeners repaint when it lands.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../render/render.dart';
import 'images.dart';

class PreviewData {
  const PreviewData(this.bytes, {required this.w, required this.h, required this.pw, required this.ph});

  final Uint8List bytes;
  final int w; // original size
  final int h;
  final int pw;
  final int ph;
}

typedef PreviewLoader = Future<PreviewData?> Function(String id);

class PreviewCache extends ChangeNotifier {
  PreviewCache(this._loader);

  final PreviewLoader _loader;
  final Map<String, ImageSource> _cache = {};
  final Map<String, Future<ImageSource?>> _pending = {};
  final Map<String, ({int r, int g, int b})> _colors = {};

  /// Synchronous lookup for renderers. Starts a load on a miss.
  ImageSource? peek(String? id) {
    if (id == null || id.isEmpty) return null;
    final hit = _cache[id];
    if (hit != null) return hit;
    load([id]);
    return null;
  }

  ({double w, double h})? sizeOf(String id) {
    final s = _cache[id];
    return s == null ? null : (w: s.w, h: s.h);
  }

  Future<void> load(Iterable<String?> ids) => Future.wait([
        // Future.wait breaks on a future that is already done (SynchronousFuture)
        // after one that isn't, so photos already here are left out.
        for (final id in ids)
          if (id != null && id.isNotEmpty && !_cache.containsKey(id)) _load(id),
      ]);

  Future<ImageSource?> _load(String id) {
    return _pending[id] ??= () async {
      try {
        final data = await _loader(id);
        if (data == null) return null;
        final img = await decodeScaled(data.bytes, data.pw, data.ph);
        final src = ImageSource(img, data.w.toDouble(), data.h.toDouble());
        _cache[id] = src;
        await _averageColor(id, img);
        notifyListeners();
        return src;
      } catch (e) {
        debugPrint('[images] preview load failed $id: $e');
        return null;
      } finally {
        _pending.remove(id);
      }
    }();
  }

  /// Forget a photo (deleted, or replaced on disk).
  void evict(String id) {
    _cache.remove(id)?.img.dispose();
    _colors.remove(id);
  }

  /// Average colour of a loaded preview, for a booklet's spine.
  ({int r, int g, int b})? averageColor(String? id) => id == null ? null : _colors[id];

  Future<void> _averageColor(String id, ui.Image img) async {
    const n = 16;
    final rec = ui.PictureRecorder();
    ui.Canvas(rec).drawImageRect(
      img,
      ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      const ui.Rect.fromLTWH(0, 0, n * 1.0, n * 1.0),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final pic = rec.endRecording();
    final small = await pic.toImage(n, n);
    pic.dispose();
    final data = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
    small.dispose();
    if (data == null) return;
    var r = 0, g = 0, b = 0;
    for (var i = 0; i < n * n * 4; i += 4) {
      r += data.getUint8(i);
      g += data.getUint8(i + 1);
      b += data.getUint8(i + 2);
    }
    const count = n * n;
    _colors[id] = (r: r ~/ count, g: g ~/ count, b: b ~/ count);
  }
}
