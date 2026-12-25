// The pages near the open spread as pictures, for the page flip to bend.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/render/render.dart';

class PageImages extends ChangeNotifier {
  PageImages(this._previews) {
    _previews.addListener(_photoArrived);
  }

  final PreviewCache _previews;

  /// Page number to its picture. [waiting] means a photo on it was not loaded.
  final _pages = <int, ({ui.Image image, bool waiting})>{};
  Zine? _zine;
  int _width = 0;

  @visibleForTesting
  Iterable<int> get held => _pages.keys;

  @visibleForTesting
  Iterable<int> get waiting => [for (final e in _pages.entries) if (e.value.waiting) e.key];

  ui.Image? operator [](int page) => _pages[page]?.image;

  /// Draws the leaves on both sides of [leaf] and lets go of the rest, so at
  /// most six pictures are kept. A changed zine or width draws them again.
  void show(Zine zine, int leaf, double width) {
    final w = width.clamp(1.0, 1200.0).round();
    if (!identical(zine, _zine) || w != _width) _clear();
    _zine = zine;
    _width = w;
    bool near(int page) => ((page - 1) ~/ 2 - leaf).abs() <= 1;
    for (final page in _pages.keys.where((p) => !near(p)).toList()) {
      _pages.remove(page)!.image.dispose();
    }
    for (var page = 1; page <= zine.pageCount; page++) {
      if (near(page) && !_pages.containsKey(page)) _pages[page] = _draw(page);
    }
  }

  ({ui.Image image, bool waiting}) _draw(int page) {
    final zine = _zine!;
    final size = zinePageSize(zine);
    final k = _width / size.widthMm;
    final recorder = ui.PictureRecorder();
    drawPage(ui.Canvas(recorder), zine, page, k: k, target: RenderTarget.thumb, getImage: _previews.peek);
    final picture = recorder.endRecording();
    // Ready within this frame, so a page is never blank while it turns.
    final image = picture.toImageSync(_width, (size.heightMm * k).round());
    picture.dispose();
    return (image: image, waiting: pageImageIds(zine.pages[page - 1]).any((id) => _previews.sizeOf(id) == null));
  }

  void _photoArrived() {
    var changed = false;
    for (final page in waiting.toList()) {
      if (!pageImageIds(_zine!.pages[page - 1]).any((id) => _previews.sizeOf(id) != null)) continue;
      _pages.remove(page)!.image.dispose();
      _pages[page] = _draw(page);
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void _clear() {
    for (final p in _pages.values) {
      p.image.dispose();
    }
    _pages.clear();
  }

  @override
  void dispose() {
    _previews.removeListener(_photoArrived);
    _clear();
    super.dispose();
  }
}
