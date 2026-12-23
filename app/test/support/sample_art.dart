// Pictures for the sample zines, ported from the demo's samples.js: abstract
// scenes and shapes drawn on a canvas (no people), stored like user photos.
// Same seeds and random sequence as the demo, so the samples look alike.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

enum SampleStyle { night, dusk, riso, botanic, sea }

typedef _Rng = double Function();

_Rng _rng(int seed) {
  var s = seed % 2147483647;
  if (s <= 0) s += 2147483646;
  return () => (s = (s * 16807) % 2147483647) / 2147483647;
}

ui.Color _hex(String hex, [double alpha = 1]) {
  final v = int.parse(hex.substring(1), radix: 16);
  return ui.Color.fromARGB((alpha * 255).round(), (v >> 16) & 255, (v >> 8) & 255, v & 255);
}

ui.Color _hsla(double h, double s, double l, double a) {
  // CSS hsl() to RGB.
  final c = (1 - (2 * l - 1).abs()) * s;
  final hp = (h % 360) / 60;
  final x = c * (1 - (hp % 2 - 1).abs());
  final (r1, g1, b1) = switch (hp.floor()) {
    0 => (c, x, 0.0),
    1 => (x, c, 0.0),
    2 => (0.0, c, x),
    3 => (0.0, x, c),
    4 => (x, 0.0, c),
    _ => (c, 0.0, x),
  };
  final m = l - c / 2;
  return ui.Color.fromARGB((a * 255).round(), ((r1 + m) * 255).round(), ((g1 + m) * 255).round(), ((b1 + m) * 255).round());
}

ui.Shader _lin(double x0, double y0, double x1, double y1, List<(double, String)> stops) => ui.Gradient.linear(
      ui.Offset(x0, y0),
      ui.Offset(x1, y1),
      [for (final s in stops) _hex(s.$2)],
      [for (final s in stops) s.$1],
    );

void _circle(ui.Canvas c, double x, double y, double r, ui.Paint p) => c.drawCircle(ui.Offset(x, y), r, p);

void _night(ui.Canvas ctx, double w, double h, _Rng r) {
  ctx.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..shader = _lin(0, 0, 0, h, [(0, '#141a3a'), (0.6, '#2b2557'), (1, '#4a2f5e')]));
  for (var i = 0; i < 70; i++) {
    final x = r() * w;
    final y = h * 0.25 + r() * h * 0.6;
    final rad = (0.01 + r() * 0.05) * w;
    final hue = const [38.0, 48.0, 330.0, 200.0][(r() * 4).floor()];
    final a = 0.35 + r() * 0.4;
    final g = ui.Gradient.radial(ui.Offset(x, y), rad, [_hsla(hue, 0.95, 0.72, a), _hsla(hue, 0.95, 0.6, 0)]);
    _circle(ctx, x, y, rad, ui.Paint()..shader = g);
  }
  final roof = ui.Path()..moveTo(0, h);
  var x = 0.0;
  while (x < w) {
    final bw = w * (0.08 + r() * 0.14);
    final bh = h * (0.12 + r() * 0.22);
    roof
      ..lineTo(x, h - bh)
      ..lineTo(x + bw, h - bh);
    x += bw;
  }
  roof
    ..lineTo(w, h)
    ..close();
  ctx.drawPath(roof, ui.Paint()..color = _hex('#0d1027'));
  final lit = ui.Paint()..color = const ui.Color.fromARGB(217, 255, 205, 120);
  for (var i = 0; i < 40; i++) {
    final wx = r() * w;
    final wy = h - r() * h * 0.2;
    ctx.drawRect(ui.Rect.fromLTWH(wx, wy, w * 0.012, h * 0.012), lit);
  }
  _circle(ctx, w * (0.2 + r() * 0.6), h * 0.16, w * 0.07, ui.Paint()..color = _hex('#f3ecd8'));
}

void _dusk(ui.Canvas ctx, double w, double h, _Rng r) {
  ctx.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..shader = _lin(0, 0, 0, h * 0.7, [(0, '#f6c9a8'), (0.55, '#e99a9a'), (1, '#9c86b8')]));
  _circle(ctx, w * (0.3 + r() * 0.4), h * 0.42, w * 0.16, ui.Paint()..color = _hex('#fff1d6'));
  const layers = ['#8d79a9', '#6b5e93', '#4c4777', '#33345a'];
  for (var i = 0; i < layers.length; i++) {
    final base = h * (0.5 + i * 0.12);
    final path = ui.Path()
      ..moveTo(0, h)
      ..lineTo(0, base);
    const steps = 6;
    for (var s = 0; s <= steps; s++) {
      final px = (s / steps) * w;
      final py = base - math.sin(s * 1.3 + i + r()) * h * 0.05 - r() * h * 0.04;
      path.quadraticBezierTo(px - w / steps / 2, py - h * 0.03, px, py);
    }
    path
      ..lineTo(w, h)
      ..close();
    ctx.drawPath(path, ui.Paint()..color = _hex(layers[i]));
  }
}

void _riso(ui.Canvas ctx, double w, double h, _Rng r) {
  ctx.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..color = _hex('#f4efe6'));
  const inks = ['#ff6c8f', '#3d7bd9', '#ffd23f', '#2bb3a0'];
  for (var i = 0; i < 7; i++) {
    final paint = ui.Paint()
      ..color = _hex(inks[i % inks.length], 0.85)
      ..blendMode = ui.BlendMode.multiply;
    final x = r() * w;
    final y = r() * h;
    if (i % 3 == 0) {
      ctx
        ..save()
        ..translate(x, y)
        ..rotate(r() * math.pi)
        ..drawRect(ui.Rect.fromLTWH(-w * 0.25, -h * 0.08, w * 0.5, h * 0.16), paint)
        ..restore();
    } else {
      _circle(ctx, x, y, w * (0.15 + r() * 0.25), paint);
    }
  }
  final dot = ui.Paint()
    ..color = _hex('#3d7bd9', 0.9)
    ..blendMode = ui.BlendMode.multiply;
  final step = w / 36;
  final by = h * (0.2 + r() * 0.6);
  for (var y = by - h * 0.12; y < by + h * 0.12; y += step) {
    for (var x = 0.0; x < w; x += step) {
      final d = 1 - (y - by).abs() / (h * 0.12);
      _circle(ctx, x + step / 2, y, (step / 2) * d * 0.9, dot);
    }
  }
}

void _botanic(ui.Canvas ctx, double w, double h, _Rng r) {
  ctx.drawRect(ui.Rect.fromLTWH(0, 0, w, h), ui.Paint()..shader = _lin(0, 0, w, h, [(0, '#e9efe1'), (1, '#d4dfc9')]));
  const greens = ['#2f6b4f', '#4f8a5b', '#7aa35f', '#1f4d3c', '#a2b86a'];
  final stem = ui.Paint()
    ..color = _hex('#2d4a3a')
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = w * 0.006;
  for (var i = 0; i < 9; i++) {
    final sx = w * (0.1 + r() * 0.8);
    final sy = h;
    final tx = sx + (r() - 0.5) * w * 0.4;
    final ty = h * (0.15 + r() * 0.4);
    final cx = (sx + tx) / 2 + (r() - 0.5) * w * 0.2;
    ctx.drawPath(
      ui.Path()
        ..moveTo(sx, sy)
        ..quadraticBezierTo(cx, (sy + ty) / 2, tx, ty),
      stem,
    );
    for (var l = 0; l < 6; l++) {
      final t = 0.25 + l * 0.12;
      final lx = sx + (tx - sx) * t;
      final ly = sy + (ty - sy) * t;
      final angle = (l.isOdd ? 1 : -1) * (0.6 + r() * 0.5);
      final color = greens[(r() * greens.length).floor()];
      ctx
        ..save()
        ..translate(lx, ly)
        ..rotate(angle)
        ..drawOval(ui.Rect.fromCenter(center: ui.Offset(w * 0.05, 0), width: w * 0.12, height: w * 0.044), ui.Paint()..color = _hex(color))
        ..restore();
    }
  }
  final berry = ui.Paint()..color = _hex('#e8a33d');
  for (var i = 0; i < 5; i++) {
    final x = w * r();
    final y = h * (0.15 + r() * 0.5);
    _circle(ctx, x, y, w * 0.02, berry);
  }
}

void _sea(ui.Canvas ctx, double w, double h, _Rng r) {
  ctx.drawRect(ui.Rect.fromLTWH(0, 0, w, h * 0.45), ui.Paint()..shader = _lin(0, 0, 0, h * 0.45, [(0, '#cfe3ef'), (1, '#f4e2c8')]));
  ctx.drawRect(ui.Rect.fromLTWH(0, h * 0.45, w, h * 0.55), ui.Paint()..shader = _lin(0, h * 0.45, 0, h, [(0, '#4b8fb0'), (1, '#18405e')]));
  for (var i = 0; i < 26; i++) {
    final y = h * 0.47 + math.pow(i / 26, 1.4) * h * 0.53;
    final paint = ui.Paint()
      ..color = const ui.Color.fromARGB(140, 255, 255, 255)
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = w * (0.002 + (i / 26) * 0.006);
    final x0 = r() * w * 0.6;
    ctx.drawLine(ui.Offset(x0, y), ui.Offset(x0 + w * (0.1 + r() * 0.35), y), paint);
  }
  ctx.drawPath(
    ui.Path()
      ..moveTo(w * 0.62, h * 0.45)
      ..lineTo(w * 0.7, h * 0.36)
      ..lineTo(w * 0.78, h * 0.4)
      ..lineTo(w * 0.9, h * 0.45)
      ..close(),
    ui.Paint()..color = _hex('#2c2a3a'),
  );
}

ui.Image? _grainTile;

Future<ui.Image> _grain() async {
  if (_grainTile != null) return _grainTile!;
  const n = 160;
  final r = _rng(7);
  final px = Uint8List(n * n * 4);
  for (var i = 0; i < px.length; i += 4) {
    final v = (r() * 255).floor();
    px[i] = px[i + 1] = px[i + 2] = v;
    px[i + 3] = 255;
  }
  final buf = await ui.ImmutableBuffer.fromUint8List(px);
  final desc = ui.ImageDescriptor.raw(buf, width: n, height: n, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await desc.instantiateCodec();
  _grainTile = (await codec.getNextFrame()).image;
  codec.dispose();
  desc.dispose();
  buf.dispose();
  return _grainTile!;
}

/// Draws one sample picture, [w] × [h] pixels.
Future<ui.Image> generateArt(SampleStyle style, int w, int h, int seed) async {
  final tile = await _grain();
  final rec = ui.PictureRecorder();
  final ctx = ui.Canvas(rec);
  final W = w.toDouble(), H = h.toDouble();
  final r = _rng(seed);
  switch (style) {
    case SampleStyle.night:
      _night(ctx, W, H, r);
    case SampleStyle.dusk:
      _dusk(ctx, W, H, r);
    case SampleStyle.riso:
      _riso(ctx, W, H, r);
    case SampleStyle.botanic:
      _botanic(ctx, W, H, r);
    case SampleStyle.sea:
      _sea(ctx, W, H, r);
  }
  // Film grain: an overlay of noise, like the demo.
  final scale = math.max(1.0, W / 900);
  final m = Float64List.fromList([scale, 0, 0, 0, 0, scale, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
  ctx.drawRect(
    ui.Rect.fromLTWH(0, 0, W, H),
    ui.Paint()
      ..shader = ui.ImageShader(tile, ui.TileMode.repeated, ui.TileMode.repeated, m)
      ..blendMode = ui.BlendMode.overlay
      ..color = const ui.Color.fromARGB(41, 0, 0, 0),
  );
  final pic = rec.endRecording();
  final img = await pic.toImage(w, h);
  pic.dispose();
  return img;
}
