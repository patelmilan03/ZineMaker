// Editing previews (1600 px) decoded once and kept for the renderer, like the
// demo's peekPreview/loadPreview. Renderers ask synchronously with [peek]; a
// miss starts a load and listeners repaint when it lands. Photos with a look
// are asked for by Photo.pictureKey and made from the same previews.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../domain/core/looks.dart';
import '../../domain/core/model.dart' show lookMark;
import '../render/render.dart';
import 'images.dart';
import 'look_image.dart';

class PreviewData {
  const PreviewData(this.bytes, {required this.w, required this.h, required this.pw, required this.ph});

  final Uint8List bytes;
  final int w; // original size
  final int h;
  final int pw;
  final int ph;
}

class _Made {
  _Made(this.source, this.used);
  final ImageSource source;
  DateTime used;
}

typedef PreviewLoader = Future<PreviewData?> Function(String id);

class PreviewCache extends ChangeNotifier {
  PreviewCache(this._loader);

  final PreviewLoader _loader;
  final Map<String, ImageSource> _cache = {};
  final Map<String, Future<ImageSource?>> _pending = {};
  final Map<String, ({int r, int g, int b})> _colors = {};

  // Pictures with a look, by photo and look, the ones made last at the end.
  final Map<String, Map<String, _Made>> _looks = {};
  // Looks being made or waiting, by picture key. One is made at a time.
  final Map<String, Future<void>> _making = {};
  Future<void> _last = Future.value();
  // The look last asked for on screen, by photo.
  final Map<String, String> _wanted = {};

  /// Pictures kept per photo. More stay only while they are on screen.
  static const _looksKept = 2;
  static const _unused = Duration(seconds: 2);

  /// Synchronous lookup for renderers, by photo id or Photo.pictureKey. Starts
  /// a load on a miss. Until a look is ready the photo shows as it was.
  ImageSource? peek(String? key) {
    if (key == null || key.isEmpty) return null;
    final at = key.indexOf(lookMark);
    if (at >= 0) {
      final id = key.substring(0, at), look = key.substring(at + 1);
      final made = _looks[id];
      final hit = made?[look];
      if (hit != null) return (hit..used = DateTime.now()).source;
      final photo = peek(id);
      if (photo != null) {
        _wanted[id] = look;
        _make(id, look, live: true);
      }
      // While the dots are being resized, the last size beats a flash of the plain photo.
      return made?.entries.where((e) => e.key.split(':').first == look.split(':').first).lastOrNull?.value.source ?? photo;
    }
    final hit = _cache[key];
    if (hit != null) return hit;
    load([key]);
    return null;
  }

  /// [live] ones are dropped if the screen has moved on to another look by the
  /// time it is their turn, as while the dot slider moves.
  Future<void> _make(String id, String look, {bool live = false}) {
    final key = '$id$lookMark$look';
    return _making[key] ??= () async {
      final before = _last;
      final done = Completer<void>();
      _last = done.future;
      try {
        await before;
        final src = _cache[id];
        if (src == null) return;
        if (live && _wanted[id] != look) {
          scheduleMicrotask(notifyListeners); // painters still showing it ask again
          return;
        }
        final img = await lookImage(src.img, LookSettings.fromKey(look));
        if (!_cache.containsKey(id)) return img.dispose();
        final made = _looks.putIfAbsent(id, () => {});
        final now = DateTime.now();
        for (final e in made.entries.take(math.max(0, made.length + 1 - _looksKept)).toList()) {
          if (now.difference(e.value.used) > _unused) made.remove(e.key)!.source.img.dispose();
        }
        made[look] = _Made(ImageSource(img, src.w, src.h), now);
        notifyListeners();
      } catch (e) {
        debugPrint('[images] look failed $key: $e');
      } finally {
        _making.remove(key);
        done.complete();
      }
    }();
  }

  ({double w, double h})? sizeOf(String id) {
    final s = _cache[id];
    return s == null ? null : (w: s.w, h: s.h);
  }

  /// Loads photos by id or Photo.pictureKey, looks included.
  Future<void> load(Iterable<String?> keys) async {
    final wanted = [for (final k in keys) if (k != null && k.isNotEmpty) k.split(lookMark)];
    await Future.wait([
      // Future.wait breaks on a future that is already done (SynchronousFuture)
      // after one that isn't, so photos already here are left out.
      for (final id in {for (final w in wanted) w.first})
        if (!_cache.containsKey(id)) _load(id),
    ]);
    await Future.wait([
      for (final w in wanted)
        if (w.length > 1 && _cache.containsKey(w.first) && !(_looks[w.first]?.containsKey(w.last) ?? false)) _make(w.first, w.last),
    ]);
  }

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
    for (final made in _looks.remove(id)?.values ?? const <_Made>[]) {
      made.source.img.dispose();
    }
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
