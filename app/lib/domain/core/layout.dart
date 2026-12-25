// Page geometry and photo transform maths. Pure functions, millimetres.
// Dart port of web/src/core/layout.ts (M2).

import 'dart:math' as math;

import 'config.dart';

const mmPerPt = 25.4 / 72;
const ptPerMm = 72 / 25.4;

/// JavaScript's Math.min(hi, Math.max(lo, v)); unlike num.clamp it never throws.
double _clamp(double v, double lo, double hi) => math.min(hi, math.max(lo, v));

class Box {
  const Box({required this.x, required this.y, required this.w, required this.h});

  factory Box.fromJson(Map<String, dynamic> json) => Box(
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        w: (json['w'] as num).toDouble(),
        h: (json['h'] as num).toDouble(),
      );

  final double x;
  final double y;
  final double w;
  final double h;

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'w': w, 'h': h};
}

enum PageRole {
  cover('cover'),
  photo('photo'),
  text('text'),
  back('back');

  const PageRole(this.key);
  final String key;

  static PageRole parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown page role: $key'));

  String toJson() => key;
}

/// Several photos on one page. The page's own photo has the first place; the
/// others are photo items in the slots of [companionSlots] (items.dart).
enum PhotoLayout {
  stacked,
  sideBySide,
  bigSmall,
  four;

  static PhotoLayout? parse(String? key) => values.where((v) => v.name == key).firstOrNull;
}

/// Which half of a photo that runs across two facing pages a page shows.
enum SpanSide { left, right }

/// Boxes a page role can hold; absent ones are null (and left out of JSON).
class PageBoxes {
  const PageBoxes({this.photo, this.title, this.full, this.caption, this.back});

  final Box? photo;
  final Box? title;
  final Box? full;
  final Box? caption;
  final Box? back;

  Map<String, Object?> toJson() => {
        if (photo != null) 'photo': photo!.toJson(),
        if (title != null) 'title': title!.toJson(),
        if (full != null) 'full': full!.toJson(),
        if (caption != null) 'caption': caption!.toJson(),
        if (back != null) 'back': back!.toJson(),
      };
}

/// Outer safe margin for a page: home printers can't print to the edge.
double pageMargin(double pageWmm) => _clamp(pageWmm * 0.07, 4, 10);

/// Boxes for every element a page role can hold, in mm from the page's
/// top-left corner.
PageBoxes pageBoxes(PageRole role, double pageWmm, double pageHmm, {bool fullBleed = false, PhotoLayout? layout, SpanSide? span}) {
  final W = pageWmm;
  final H = pageHmm;
  final m = pageMargin(W);
  final inset = m * 1.35;
  if (role == PageRole.photo && span != null) {
    // One photo across both pages: the box is two pages wide; this page shows its half.
    final edge = fullBleed ? 0.0 : m;
    return PageBoxes(photo: Box(x: span == SpanSide.left ? edge : edge - W, y: edge, w: 2 * W - 2 * edge, h: H - 2 * edge));
  }
  if (role == PageRole.photo && layout != null) {
    final gap = m / 2;
    final iw = W - 2 * m;
    final ih = H - 2 * m;
    final halfW = (iw - gap) / 2, halfH = (ih - gap) / 2;
    return PageBoxes(
      photo: switch (layout) {
        PhotoLayout.stacked => Box(x: m, y: m, w: iw, h: halfH),
        PhotoLayout.sideBySide => Box(x: m, y: m, w: halfW, h: ih),
        PhotoLayout.bigSmall => Box(x: m, y: m, w: iw, h: ((ih - gap) * 5) / 7),
        PhotoLayout.four => Box(x: m, y: m, w: halfW, h: halfH),
      },
    );
  }
  if (fullBleed && (role == PageRole.cover || role == PageRole.photo)) {
    // Photo runs edge to edge. On the cover the title sits over its lower part.
    final photo = Box(x: 0, y: 0, w: W, h: H);
    if (role == PageRole.photo) return PageBoxes(photo: photo);
    final titleTop = H * 0.78;
    return PageBoxes(photo: photo, title: Box(x: m, y: titleTop, w: W - 2 * m, h: H - m - titleTop));
  }
  switch (role) {
    case PageRole.cover:
      final photoBottom = H * 0.74;
      final titleTop = photoBottom + m * 0.5;
      return PageBoxes(
        photo: Box(x: m, y: m, w: W - 2 * m, h: photoBottom - m),
        title: Box(x: m, y: titleTop, w: W - 2 * m, h: H - m - titleTop),
      );
    case PageRole.photo:
      return PageBoxes(photo: Box(x: m, y: m, w: W - 2 * m, h: H - 2 * m));
    case PageRole.text:
      return PageBoxes(
        full: Box(x: inset, y: inset, w: W - 2 * inset, h: H - 2 * inset),
        caption: Box(x: inset, y: H * 0.5, w: W - 2 * inset, h: H * 0.5 - inset),
      );
    case PageRole.back:
      return PageBoxes(back: Box(x: inset, y: H * 0.62, w: W - 2 * inset, h: H * 0.38 - inset * 1.2));
  }
}

// ---------------------------------------------------------------------------
// Font sizes (points) derived from the page width.
// ---------------------------------------------------------------------------
class PtRange {
  const PtRange({required this.max, required this.min});

  final double max;
  final double min;

  Map<String, Object?> toJson() => {'max': max, 'min': min};
}

double captionSizePt(double pageWmm) {
  final c = typeSettings.caption;
  return _clamp(pageWmm / c.divisor, c.min, c.max);
}

PtRange fullTextRangePt(double pageWmm, [TextSize size = TextSize.medium]) {
  final f = typeSettings.full;
  final max = _clamp(pageWmm / f.maxDivisor, f.maxMin, f.maxMax) * size.scale;
  return PtRange(max: max, min: math.min(max, _clamp(pageWmm / f.minDivisor, f.minMin, f.minMax)));
}

PtRange titleRangePt(double pageWmm, {bool label = false}) {
  final t = label ? typeSettings.label : typeSettings.title;
  return PtRange(max: math.min(pageWmm / t.maxDivisor, t.maxMax), min: t.minPt);
}

double backSizePt(double pageWmm) {
  final b = typeSettings.back;
  return _clamp(pageWmm / b.divisor, b.min, b.max);
}

// ---------------------------------------------------------------------------
// Photo transform.
// A photo has: mode fill | fit, zoom (>= 1), quarter turns (0..3),
// fine rotation (degrees), pan (fraction of the visible box's size).
// ---------------------------------------------------------------------------
enum PhotoMode {
  fill('fill'),
  fit('fit');

  const PhotoMode(this.key);
  final String key;

  static PhotoMode parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown photo mode: $key'));

  String toJson() => key;
}

/// What the photo maths reads. Missing values fall back to their defaults
/// (zoom 1, no turns, no pan), as in the demo.
abstract interface class PhotoTransform {
  PhotoMode get mode;
  double? get zoom;
  double? get quarter;
  double? get fine;
  double? get panX;
  double? get panY;
}

/// A loose transform, e.g. from a fixture or a partly filled form.
class PhotoInput implements PhotoTransform {
  const PhotoInput({required this.mode, this.zoom, this.quarter, this.fine, this.panX, this.panY});

  factory PhotoInput.fromJson(Map<String, dynamic> json) => PhotoInput(
        mode: PhotoMode.parse(json['mode'] as String),
        zoom: (json['zoom'] as num?)?.toDouble(),
        quarter: (json['quarter'] as num?)?.toDouble(),
        fine: (json['fine'] as num?)?.toDouble(),
        panX: (json['panX'] as num?)?.toDouble(),
        panY: (json['panY'] as num?)?.toDouble(),
      );

  @override
  final PhotoMode mode;
  @override
  final double? zoom;
  @override
  final double? quarter;
  @override
  final double? fine;
  @override
  final double? panX;
  @override
  final double? panY;
}

class ResolvedPhoto {
  const ResolvedPhoto({
    required this.clip,
    required this.cx,
    required this.cy,
    required this.scale,
    required this.angle,
    required this.panX,
    required this.panY,
    required this.dpi,
  });

  final Box clip;
  final double cx;
  final double cy;
  final double scale; // mm per original px
  final double angle;
  final double panX;
  final double panY;
  final double dpi;

  Map<String, Object?> toJson() => {
        'clip': clip.toJson(),
        'cx': cx,
        'cy': cy,
        'scale': scale,
        'angle': angle,
        'panX': panX,
        'panY': panY,
        'dpi': dpi,
      };
}

/// JavaScript's `v || 0`: null and 0 both mean "not set".
double _orZero(double? v) => v ?? 0;

double photoAngleRad(PhotoTransform photo) => ((_orZero(photo.quarter) * 90 + _orZero(photo.fine)) * math.pi) / 180;

/// Smallest scale (mm per image px) at which the rotated photo covers the box.
double coverScale(double boxW, double boxH, double imgW, double imgH, double angle) {
  final c = math.cos(angle).abs();
  final s = math.sin(angle).abs();
  final bw = boxW * c + boxH * s; // box's bounding size in the photo's frame
  final bh = boxW * s + boxH * c;
  return math.max(bw / imgW, bh / imgH);
}

/// Largest scale at which the whole rotated photo fits inside the box.
double containScale(double boxW, double boxH, double imgW, double imgH, double angle) {
  final c = math.cos(angle).abs();
  final s = math.sin(angle).abs();
  return math.min(boxW / (imgW * c + imgH * s), boxH / (imgW * s + imgH * c));
}

/// In Fit mode the visible box is the slot minus a paper-coloured border.
Box fitInnerBox(Box slot) {
  final b = math.min(slot.w, slot.h) * photoLimits.fitBorderRatio;
  return Box(x: slot.x + b, y: slot.y + b, w: slot.w - 2 * b, h: slot.h - 2 * b);
}

({double x, double y}) _clampPanFill(double px, double py, Box box, double imgW, double imgH, double scale, double angle) {
  final c = math.cos(angle);
  final s = math.sin(angle);
  final ac = c.abs();
  final as = s.abs();
  final bw = box.w * ac + box.h * as;
  final bh = box.w * as + box.h * ac;
  final limX = math.max(0.0, (imgW * scale - bw) / 2);
  final limY = math.max(0.0, (imgH * scale - bh) / 2);
  // Into the photo's frame, clamp, and back.
  var ux = px * c + py * s;
  var uy = -px * s + py * c;
  ux = _clamp(ux, -limX, limX);
  uy = _clamp(uy, -limY, limY);
  return (x: ux * c - uy * s, y: ux * s + uy * c);
}

({double x, double y}) _clampPanFit(double px, double py, Box box, double imgW, double imgH, double scale, double angle) {
  final ac = math.cos(angle).abs();
  final as = math.sin(angle).abs();
  final bW = scale * (imgW * ac + imgH * as);
  final bH = scale * (imgW * as + imgH * ac);
  final limX = math.max(0.0, (bW - box.w) / 2);
  final limY = math.max(0.0, (bH - box.h) / 2);
  return (x: _clamp(px, -limX, limX), y: _clamp(py, -limY, limY));
}

/// Resolve a photo inside its slot.
/// imgW/imgH are the ORIGINAL pixel dimensions (resolution-independent maths).
ResolvedPhoto resolvePhoto(Box slot, PhotoTransform photo, double imgW, double imgH) {
  final angle = photoAngleRad(photo);
  final z = photo.zoom;
  final zoom = _clamp(z == null || z == 0 ? 1 : z, photoLimits.zoomMin, photoLimits.zoomMax);
  final fit = photo.mode == PhotoMode.fit;
  final box = fit ? fitInnerBox(slot) : slot;
  final base = fit ? containScale(box.w, box.h, imgW, imgH, angle) : coverScale(box.w, box.h, imgW, imgH, angle);
  final scale = base * zoom;
  final rawX = _orZero(photo.panX) * box.w;
  final rawY = _orZero(photo.panY) * box.h;
  final pan = fit
      ? _clampPanFit(rawX, rawY, box, imgW, imgH, scale, angle)
      : _clampPanFill(rawX, rawY, box, imgW, imgH, scale, angle);
  return ResolvedPhoto(
    clip: box,
    cx: box.x + box.w / 2 + pan.x,
    cy: box.y + box.h / 2 + pan.y,
    scale: scale,
    angle: angle,
    panX: pan.x / box.w,
    panY: pan.y / box.h,
    dpi: 25.4 / scale,
  );
}

enum DpiStatus {
  ok('ok'),
  warn('warn'),
  low('low');

  const DpiStatus(this.key);
  final String key;

  String toJson() => key;
}

/// How far a photo can move each way, as a fraction of its visible box
/// (0 when it has no room to move). Used by the advanced position sliders.
({double x, double y}) panLimitFractions(Box slot, PhotoTransform photo, double imgW, double imgH) {
  PhotoInput withPan(double px, double py) =>
      PhotoInput(mode: photo.mode, zoom: photo.zoom, quarter: photo.quarter, fine: photo.fine, panX: px, panY: py);
  final x = resolvePhoto(slot, withPan(1e6, 0), imgW, imgH).panX;
  final y = resolvePhoto(slot, withPan(0, 1e6), imgW, imgH).panY;
  return (x: x.abs(), y: y.abs());
}

/// Pixels a photo needs to fill a box of this size (mm) at a given print resolution.
({int w, int h}) pixelsFor(double wMm, double hMm, double dpi) => (w: (wMm / 25.4 * dpi).ceil(), h: (hMm / 25.4 * dpi).ceil());

/// ok | warn | low for a photo's effective print resolution.
DpiStatus dpiStatus(double dpi) {
  if (dpi >= printSettings.goodDpi * 0.98) return DpiStatus.ok; // tolerate rounding
  if (dpi >= printSettings.lowDpi) return DpiStatus.warn;
  return DpiStatus.low;
}
