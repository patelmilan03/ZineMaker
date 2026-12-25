// A book whose pages bend and follow the finger. Hold a page and it stays
// where it is, even halfway; let go and it finishes the turn or falls back.
// The curve is the web prototype's book (AZ.Book.render).

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../core/theme.dart';
import 'page_images.dart';

/// Leaves per second that count as a flick.
const _flick = 0.8;

/// How much of a leaf a slow drag must lift for the turn to finish.
const _enough = 0.3;

/// Width of a page turn under the finger, in page widths.
const _reach = 1.7;

double _clamp(double v, double a, double b) => v < a ? a : (v > b ? b : v);
double _lerp(double a, double b, double t) => a + (b - a) * t;
double _ease(double t) {
  t = _clamp(t, 0, 1);
  return t * t * (3 - 2 * t);
}

class PageFlipBook extends StatefulWidget {
  const PageFlipBook({super.key, required this.zine, required this.previews, this.initial = 0, this.onTurned});

  final Zine zine;
  final PreviewCache previews;

  /// Leaves turned when the book opens.
  final int initial;

  /// Called with the leaves turned as soon as a turn is decided.
  final ValueChanged<int>? onTurned;

  @override
  State<PageFlipBook> createState() => PageFlipBookState();
}

class PageFlipBookState extends State<PageFlipBook> with SingleTickerProviderStateMixin {
  // How many leaves are turned: 2.5 is the third leaf halfway.
  late final AnimationController _t = AnimationController.unbounded(vsync: this, value: widget.initial.toDouble())..addListener(_keepPictures);
  late final PageImages _images = PageImages(widget.previews);
  late int _target = widget.initial; // the resting place it is heading for
  double _startT = 0, _dx = 0, _last = 0;
  double _pageWidth = 1, _pictureWidth = 1;
  int _lo = 0, _hi = 0; // a drag stays between these two resting places
  bool _dragging = false;
  double? _caught; // speed of the turn a finger just stopped
  Timer? _hold;
  bool _held = false;

  int get _leaves => widget.zine.pageCount ~/ 2;
  bool get _still => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

  @visibleForTesting
  double get t => _t.value;

  @visibleForTesting
  PageImages get images => _images;

  @override
  void dispose() {
    _hold?.cancel();
    _t.dispose();
    _images.dispose();
    super.dispose();
  }

  void _keepPictures() => _images.show(widget.zine, _t.value.floor(), _pictureWidth);

  /// Turns one leaf on (1) or back (-1).
  void turn(int dir) => _go(_target + dir);

  /// Opens at [to] without turning the leaves between.
  void jump(int to) {
    _decide(to);
    _t.value = _target.toDouble();
  }

  void _decide(int to) {
    final next = to.clamp(0, _leaves);
    if (next == _target) return;
    _target = next;
    widget.onTurned?.call(next);
  }

  void _go(int to, {double? velocity}) {
    final speed = velocity ?? _caught ?? (_t.isAnimating ? _t.velocity : 0);
    _caught = null;
    _decide(to);
    if (_still) {
      _t.value = _target.toDouble();
      return;
    }
    // Critically damped: it settles without a bounce.
    final spring = SpringDescription.withDampingRatio(mass: 1, stiffness: 60, ratio: 1);
    _t.animateWith(SpringSimulation(spring, _t.value, _target.toDouble(), _clamp(speed, -6, 6), snapToEnd: true));
  }

  // ---------------------------------------------------------------- finger

  /// A finger on a turning page stops it.
  void _down(DragDownDetails d) {
    _held = false;
    _caught = null;
    if (!_t.isAnimating) return;
    _caught = _t.velocity;
    _t.stop();
    _hold?.cancel();
    _hold = Timer(const Duration(milliseconds: 250), () => _held = true);
  }

  void _start(DragStartDetails d) {
    _dragging = true;
    _hold?.cancel();
    _caught = null;
    _t.stop();
    _startT = _t.value;
    _dx = _last = 0;
    final near = _startT.round();
    final resting = _isRest(_startT);
    // From rest: one leaf either way. Caught mid-turn: only that leaf.
    _lo = (resting ? near - 1 : _startT.floor()).clamp(0, _leaves);
    _hi = (resting ? near + 1 : _startT.ceil()).clamp(0, _leaves);
  }

  static bool _isRest(double t) => (t - t.round()).abs() < 0.02;

  void _update(DragUpdateDetails d) {
    final delta = d.primaryDelta ?? 0;
    _dx += delta;
    if (delta != 0) _last = delta;
    if (_still) return;
    _t.value = _clamp(_startT - _dx / (_pageWidth * _reach), _lo.toDouble(), _hi.toDouble());
  }

  void _end(DragEndDetails d) {
    _dragging = false;
    if (_still) {
      if (_dx.abs() > 24) turn(_dx < 0 ? 1 : -1);
      return;
    }
    final v = -(d.primaryVelocity ?? 0) / (_pageWidth * _reach);
    final int to;
    if (v.abs() > _flick) {
      to = v > 0 ? t.floor() + 1 : t.ceil() - 1;
    } else if (_isRest(_startT)) {
      final moved = t - _startT;
      to = moved.abs() < _enough ? _startT.round() : (moved > 0 ? t.ceil() : t.floor());
    } else {
      to = _last < 0 ? t.ceil() : t.floor(); // the way it was last moved
    }
    _go(to.clamp(_lo, _hi), velocity: v);
  }

  /// Also called when the touch turns out to be a tap; that is not a drag.
  void _cancel() {
    if (_dragging) {
      _dragging = false;
      _go(t.round());
    }
  }

  void _tap(TapUpDetails d, double width) {
    _hold?.cancel();
    // A page held for a while just goes on where it was going.
    _held ? _go(_target) : turn(d.localPosition.dx > width / 2 ? 1 : -1);
    _held = false;
  }

  void _tapCancel() {
    // Neither a tap nor a sideways drag: carry on with the turn.
    if (!_dragging && _caught != null) _go(_target);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = zinePageSize(widget.zine);
        final aspect = size.widthMm / size.heightMm;
        final w = _pageWidth = math.max(1, math.min(math.min(box.maxWidth * 0.45, box.maxHeight * 0.78 * aspect), 420));
        final closed = _clamp(math.min(box.maxWidth * 0.78 / w, box.maxHeight * 0.8 * aspect / w), 1, 1.6);
        _pictureWidth = w * closed * MediaQuery.devicePixelRatioOf(context);
        _keepPictures();
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tap(d, box.maxWidth),
          onTapCancel: _tapCancel,
          onHorizontalDragDown: _down,
          onHorizontalDragStart: _start,
          onHorizontalDragUpdate: _update,
          onHorizontalDragEnd: _end,
          onHorizontalDragCancel: _cancel,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: PageFlipPainter(t: _t, images: _images, leaves: _leaves, pageWidth: w, aspect: aspect, closedScale: closed),
            ),
          ),
        );
      });
}

/// One leaf as a bent grid: screen points, distances and angles.
typedef _Grid = ({Float32List at, Float64List depth, Float64List angle});

class PageFlipPainter extends CustomPainter {
  PageFlipPainter({
    required this.t,
    required this.images,
    required this.leaves,
    required this.pageWidth,
    required this.aspect,
    required this.closedScale,
  }) : super(repaint: Listenable.merge([t, images]));

  final Animation<double> t;
  final PageImages images;
  final int leaves;
  final double pageWidth, aspect, closedScale;

  static const _nx = 26, _ny = 8, _row = _nx + 1;
  static const _tilt = -0.3; // the camera looks down a little

  @override
  void paint(Canvas canvas, Size size) {
    final v = _clamp(t.value, 0, leaves.toDouble());
    final open = _ease(math.min(1, math.min(v, leaves - v)));
    // A closed book is centred on its cover, an open one on its fold.
    final shift = v < 1 ? -0.5 * (1 - _ease(v)) : (v > leaves - 1 ? 0.5 * _ease(v - leaves + 1) : 0.0);
    final cam = _Camera(size, pageWidth * _lerp(closedScale, 1, open), shift);
    final turning = v == v.floorToDouble() ? null : v.floor();
    final left = v.floor() - 1; // top of the turned pile
    final right = turning == null ? v.floor() : turning + 1; // top of the other pile
    _deskShadow(canvas, cam, left >= 0, right < leaves);
    if (left >= 0) _leaf(canvas, cam, left, v, open);
    if (right < leaves) _leaf(canvas, cam, right, v, open);
    if (turning != null) {
      _castShadow(canvas, cam, turning, v, open);
      _leaf(canvas, cam, turning, v, open);
    }
  }

  /// Angle of leaf [i] at [s] (0 the fold, 1 the outer edge) and [y] (0 bottom,
  /// 1 top). 0 lies flat on the right, pi lies flat on the left.
  double _angle(int i, double v, double open, double s, double y) {
    final p = _clamp(v - i, 0, 1);
    final under = math.max(0, i - v.floor());
    final rest = 0.42 * open * (1 - math.min(0.5, under * 0.06));
    // The top corner trails the bottom one, so the leaf twists as it lifts.
    final pj = _clamp(p * 1.16 - 0.16 * y * math.sin(math.pi * p), 0, 1);
    final pp = p >= 1 ? 1.0 : (p <= 0 ? 0.0 : _ease(pj) * 0.35 + pj * 0.65);
    final bend = math.sin(math.pi * pp) * 1.25;
    final r0 = rest * math.exp(-s * 6.5);
    return _clamp(r0 + (math.pi - 2 * r0) * pp + bend * (s - 0.42), 0, math.pi);
  }

  _Grid _grid(_Camera cam, int i, double v, double open) {
    const count = _row * (_ny + 1);
    final at = Float32List(count * 2);
    final depth = Float64List(count), angle = Float64List(count);
    var q = 0;
    for (var j = 0; j <= _ny; j++) {
      var x = 0.0, z = 0.0;
      for (var k = 0; k <= _nx; k++, q++) {
        final f = _angle(i, v, open, k / _nx, j / _ny);
        if (k > 0) {
          x += math.cos(f) / _nx;
          z += math.sin(f) / _nx;
        }
        final (o, d) = cam.project(x, (j / _ny - 0.5) / aspect, z);
        at[q * 2] = o.dx;
        at[q * 2 + 1] = o.dy;
        depth[q] = d;
        angle[q] = f;
      }
    }
    return (at: at, depth: depth, angle: angle);
  }

  void _leaf(Canvas canvas, _Camera cam, int i, double v, double open) {
    final g = _grid(cam, i, v, open);
    int corner(int cell) => (cell ~/ _nx) * _row + cell % _nx;
    // Canvas has no depth test: paint the cells furthest first.
    final far = Float64List(_nx * _ny);
    final front = List<bool>.filled(_nx * _ny, true);
    for (var c = 0; c < far.length; c++) {
      final a = corner(c), b = a + 1, d = a + _row, e = d + 1;
      far[c] = g.depth[a] + g.depth[b] + g.depth[d] + g.depth[e];
      // The side facing us is the sign of the cell's area on screen.
      double dx(int m, int n) => g.at[n * 2] - g.at[m * 2];
      double dy(int m, int n) => g.at[n * 2 + 1] - g.at[m * 2 + 1];
      front[c] = dx(a, e) * dy(b, d) - dy(a, e) * dx(b, d) < 0;
    }
    final cells = [for (var c = 0; c < far.length; c++) c]..sort((m, n) => far[n].compareTo(far[m]));
    // One call per run of cells that show the same side.
    for (var n = 0; n < cells.length;) {
      final side = front[cells[n]];
      final index = <int>[];
      for (; n < cells.length && front[cells[n]] == side; n++) {
        final a = corner(cells[n]), d = a + _row;
        index.addAll([a, a + 1, d + 1, a, d + 1, d]);
      }
      _draw(canvas, g, index, side, images[side ? 2 * i + 1 : 2 * i + 2], open);
    }
  }

  void _draw(Canvas canvas, _Grid g, List<int> index, bool front, ui.Image? image, double open) {
    final w = (image?.width ?? 1).toDouble(), h = (image?.height ?? 1).toDouble();
    final texture = Float32List(g.at.length), colours = Int32List(g.angle.length);
    final flip = front ? 1.0 : -1.0;
    for (var q = 0; q < colours.length; q++) {
      final s = q % _row / _nx, y = q ~/ _row / _ny, f = g.angle[q];
      texture[q * 2] = (front ? s : 1 - s) * w;
      texture[q * 2 + 1] = (1 - y) * h;
      // Light from the upper left, in front; darker in the fold.
      final nx = -math.sin(f) * flip, nz = math.cos(f) * flip;
      final lit = math.max(0, (nx * -0.35 - math.sin(_tilt) * nz * 0.5 + math.cos(_tilt) * nz * 0.8) / 1.0062);
      final l = (_clamp((0.62 + 0.44 * lit) * (1 - open * 0.34 * math.exp(-s * 15)), 0, 1) * 255).round();
      colours[q] = 0xFF000000 | l << 16 | l << 8 | l;
    }
    final vertices = ui.Vertices.raw(
      VertexMode.triangles,
      g.at,
      textureCoordinates: image == null ? null : texture,
      colors: colours,
      indices: Uint16List.fromList(index),
    );
    final paint = Paint();
    final shader = image == null
        ? null
        : ui.ImageShader(image, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage, filterQuality: FilterQuality.medium);
    shader == null ? paint.color = ZmFixed.zinePaper : paint.shader = shader;
    canvas.drawVertices(vertices, BlendMode.modulate, paint);
    vertices.dispose();
    shader?.dispose();
  }

  Path _flat(_Camera cam, double from, double to) {
    final h = 0.5 / aspect;
    return Path()
      ..addPolygon([for (final (x, y) in [(from, -h), (to, -h), (to, h), (from, h)]) cam.project(x, y, 0).$1], true);
  }

  void _deskShadow(Canvas canvas, _Camera cam, bool left, bool right) => canvas.drawPath(
        _flat(cam, left ? -1 : 0, right ? 1 : 0).shift(const Offset(8, 14)),
        Paint()
          ..color = ZmFixed.shade.withAlpha(0x59)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );

  /// The lifted leaf's soft shadow on the pages under it.
  void _castShadow(Canvas canvas, _Camera cam, int i, double v, double open) {
    final p = _clamp(v - i, 0, 1);
    var x = 0.0;
    for (var k = 1; k <= _nx; k++) {
      x += math.cos(_angle(i, v, open, k / _nx, 0.5)) / _nx;
    }
    // Falls to the right, away from the light; reaches further than the leaf.
    final edge = _clamp(x + 0.22 * math.sin(math.pi * p), -1, 1);
    if (edge.abs() < 0.02) return;
    canvas
      ..save()
      ..clipPath(_flat(cam, i > 0 ? -1 : 0, i < leaves - 1 ? 1 : 0))
      ..drawPath(
        _flat(cam, 0, edge),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.32 * math.sin(math.pi * p))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PageFlipPainter old) => true;
}

/// Page units (1 is a page width, y up, z towards the reader) to screen.
class _Camera {
  _Camera(Size size, this.scale, this.shift)
      : c = size.center(Offset.zero),
        d = size.height * 2.1;

  final Offset c;
  final double d, scale, shift;
  static final _co = math.cos(PageFlipPainter._tilt), _si = math.sin(PageFlipPainter._tilt);

  /// The point on screen and its distance from the eye.
  (Offset, double) project(double x, double y, double z) {
    final px = (x + shift) * scale, py = y * scale, pz = z * scale;
    final ry = py * _co - pz * _si, rz = py * _si + pz * _co;
    final dist = d - rz, k = d / dist;
    return (Offset(c.dx + px * k, c.dy - ry * k), dist);
  }
}
