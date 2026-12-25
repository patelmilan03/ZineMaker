// Draws stickers and finger drawing. Dart port of web/src/render/decor.ts;
// render.dart calls it for every page, so screen and print agree (D2c).

import 'dart:math' as math;
import 'dart:ui' as ui;

import '../../domain/core/config.dart';
import '../../domain/core/decor.dart';
import '../../domain/core/rich_text.dart';
import 'render.dart' show fillRun, hexColor;

/// Bold words centred on 0,0, made smaller until they fit [maxW].
void _words(ui.Canvas canvas, String text, FontId font, double sizePx, double maxW, ui.Color color) {
  final em = styledCharEm(font, true, const []);
  var wide = 0.0;
  for (var i = 0; i < text.length; i++) {
    wide += em(text.codeUnitAt(i), i);
  }
  final px = math.min(sizePx, maxW / wide);
  fillRun(canvas, text, -wide * px / 2, capEm[font]! * px / 2, sizePx: px, font: font, bold: true, color: color);
}

void _tape(ui.Canvas canvas, double w, double h, ui.Color base, ui.Color stripe) {
  final nick = h * 0.08; // torn ends
  final edge = ui.Path()
    ..moveTo(-w / 2, -h / 2)
    ..lineTo(w / 2, -h / 2);
  for (var i = 0; i < 6; i++) {
    edge.lineTo(w / 2 - (i.isOdd ? 0 : nick), -h / 2 + (i + 0.5) * h / 6);
  }
  edge
    ..lineTo(w / 2, h / 2)
    ..lineTo(-w / 2, h / 2);
  for (var i = 5; i >= 0; i--) {
    edge.lineTo(-w / 2 + (i.isOdd ? 0 : nick), -h / 2 + (i + 0.5) * h / 6);
  }
  edge.close();
  canvas.clipPath(edge);
  canvas.drawRect(ui.Rect.fromLTWH(-w / 2, -h / 2, w, h), ui.Paint()..color = base.withValues(alpha: base.a * 0.93));
  final paint = ui.Paint()..color = stripe.withValues(alpha: stripe.a * 0.93);
  final step = w / math.max(4, (w / h * 2.4 + 0.5).floor());
  final lean = h * 0.35;
  for (var x = -w / 2; x < w / 2 + lean; x += step) {
    canvas.drawPath(
      ui.Path()
        ..moveTo(x, -h / 2)
        ..lineTo(x + 0.45 * step, -h / 2)
        ..lineTo(x + 0.45 * step - lean, h / 2)
        ..lineTo(x - lean, h / 2)
        ..close(),
      paint,
    );
  }
}

/// One sticker on a page of [W] x [H] mm.
void drawSticker(ui.Canvas canvas, Sticker s, double W, double H, double k) {
  final w = s.w * W * k, h = s.h * H * k;
  final lw = math.max(1.0, W * k * 0.006);
  final r = math.min(w, h) / 2;
  ui.Paint line(double width, [String color = stickerInk]) => ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = ui.StrokeJoin.round
    ..strokeCap = ui.StrokeCap.round
    ..color = hexColor(color);
  ui.Paint fill(String usual) => ui.Paint()..color = hexColor(s.color ?? usual);
  void outlined(ui.Path path, String usual) => canvas
    ..drawPath(path, fill(usual))
    ..drawPath(path, line(lw));

  canvas.save();
  canvas.translate((s.x + s.w / 2) * W * k, (s.y + s.h / 2) * H * k);
  canvas.rotate(s.rotation * math.pi / 180);
  final tape = tapes[s.kind];
  final word = stickerWords(s.kind);
  if (tape != null) {
    _tape(canvas, w, h, hexColor(s.color ?? tape.$1), s.color == null ? hexColor(tape.$2) : hexColor('#ffffff', 0.4));
  } else if (word != null) {
    final letter = word.text.length == 1;
    final bw = letter ? math.min(w, h * 0.86) : w;
    final bh = letter ? h : math.min(h, w * 0.5);
    canvas.drawRect(ui.Rect.fromLTWH(-bw / 2, -bh / 2, bw, bh), fill(word.color));
    canvas.drawRect(ui.Rect.fromLTWH(-bw / 2 + lw / 2, -bh / 2 + lw / 2, bw - lw, bh - lw), line(lw));
    _words(canvas, word.text, word.font, bh * 0.8, bw * 0.8, hexColor(onStickerColor(s.color ?? word.color)));
  } else {
    switch (s.kind) {
      case 'star':
        final path = ui.Path();
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final q = r * (i.isOdd ? 0.46 : 0.97);
          i == 0 ? path.moveTo(math.cos(a) * q, math.sin(a) * q) : path.lineTo(math.cos(a) * q, math.sin(a) * q);
        }
        outlined(path..close(), '#f7e65a');
      case 'smile':
        outlined(ui.Path()..addOval(ui.Rect.fromCircle(center: ui.Offset.zero, radius: r * 0.94)), '#ff96bb');
        final face = ui.Path();
        for (final side in [-1, 1]) {
          face
            ..moveTo(side * r * 0.3, -r * 0.3)
            ..lineTo(side * r * 0.3, -r * 0.06);
        }
        face
          ..moveTo(-r * 0.45, r * 0.2)
          ..quadraticBezierTo(0, r * 0.75, r * 0.45, r * 0.2);
        canvas.drawPath(face, line(lw * 1.5));
      case 'heart':
        outlined(
          ui.Path()
            ..moveTo(0, r * 0.85)
            ..cubicTo(-r * 1.5, -r * 0.2, -r * 0.75, -r * 1.25, 0, -r * 0.4)
            ..cubicTo(r * 0.75, -r * 1.25, r * 1.5, -r * 0.2, 0, r * 0.85),
          '#e0246f',
        );
      case 'postmark':
        final color = s.color ?? '#b3134f';
        final ring = ui.Rect.fromCircle(center: ui.Offset.zero, radius: r * 0.92);
        final dashes = ui.Path();
        for (var i = 0; i < 36; i++) {
          dashes.addArc(ring, i * math.pi / 18, math.pi / 36);
        }
        dashes.addOval(ui.Rect.fromCircle(center: ui.Offset.zero, radius: r * 0.72));
        canvas.drawPath(dashes, line(lw, color)..strokeCap = ui.StrokeCap.butt);
        _words(canvas, 'BY HAND', FontId.condensed, r * 0.44, r * 1.2, hexColor(color));
      case 'circle':
        canvas.drawOval(ui.Rect.fromLTWH(-w / 2, -h / 2, w, h), fill('#ff96bb'));
      case 'square':
        canvas.drawRect(ui.Rect.fromLTWH(-w / 2, -h / 2, w, h), fill('#f7e65a'));
      case 'triangle':
        canvas.drawPath(
          ui.Path()
            ..moveTo(0, -h / 2)
            ..lineTo(w / 2, h / 2)
            ..lineTo(-w / 2, h / 2)
            ..close(),
          fill('#0b4a3e'),
        );
      case 'frame':
        canvas.drawRect(
          ui.Rect.fromLTWH(-w / 2 + lw * 1.2, -h / 2 + lw * 1.2, w - lw * 2.4, h - lw * 2.4),
          line(lw * 2.4, s.color ?? stickerInk),
        );
      case 'line' || 'arrow':
        final e = w / 2 - lw * 2;
        final path = ui.Path()
          ..moveTo(-e, 0)
          ..lineTo(e, 0);
        if (s.kind == 'arrow') {
          final a = math.min(h * 0.45, w * 0.24);
          path
            ..moveTo(e - a, -a)
            ..lineTo(e, 0)
            ..lineTo(e - a, a);
        }
        canvas.drawPath(path, line(lw * 2.6, s.color ?? stickerInk));
    }
  }
  canvas.restore();
}

/// One line of the drawing: smooth curves through the middles of its points.
void drawStroke(ui.Canvas canvas, Stroke s, double W, double H, double k) {
  final p = [for (var i = 0; i < s.points.length; i++) s.points[i] * (i.isOdd ? H : W) * k];
  if (p.length < 2) return;
  final marker = s.tool == StrokeTool.marker;
  final width = math.max(0.6, s.width * W * k * s.tool.width);
  final paint = ui.Paint()
    ..color = hexColor(s.color, s.tool.alpha)
    ..blendMode = marker ? ui.BlendMode.multiply : ui.BlendMode.srcOver;
  if (p.length < 4) {
    canvas.drawCircle(ui.Offset(p[0], p[1]), width / 2, paint);
    return;
  }
  paint
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = ui.StrokeJoin.round
    ..strokeCap = marker ? ui.StrokeCap.butt : ui.StrokeCap.round;
  final path = ui.Path()..moveTo(p[0], p[1]);
  var i = 2;
  for (; i < p.length - 2; i += 2) {
    path.quadraticBezierTo(p[i], p[i + 1], (p[i] + p[i + 2]) / 2, (p[i + 1] + p[i + 3]) / 2);
  }
  path.lineTo(p[i], p[i + 1]);
  canvas.drawPath(path, paint);
}
