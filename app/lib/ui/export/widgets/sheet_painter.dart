// A printed sheet side as it comes out of the printer.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/core/imposition.dart' show Imposition;
import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/render/render.dart';
import '../../core/theme.dart';

/// One printed sheet side: pages where they print, page-edge lines, page
/// number tags and the dashed cut (the demo's drawSheets).
class SheetPainter extends CustomPainter {
  SheetPainter({required this.zine, required this.plan, required this.sideIndex, required this.previews}) : super(repaint: previews);

  final Zine zine;
  final Imposition plan;
  final int sideIndex;
  final PreviewCache previews;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / plan.sheetWidthMm;
    final side = plan.sides[sideIndex];
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (final cell in side.cells) {
      canvas.save();
      if (cell.rotation == 180) {
        canvas.translate((cell.xMm + cell.widthMm) * k, (cell.yMm + cell.heightMm) * k);
        canvas.rotate(math.pi);
      } else {
        canvas.translate(cell.xMm * k, cell.yMm * k);
      }
      drawPage(canvas, zine, cell.page, k: k, target: RenderTarget.print, getImage: previews.peek);
      canvas.restore();
      final r = Rect.fromLTWH(cell.xMm * k + 0.5, cell.yMm * k + 0.5, cell.widthMm * k - 1, cell.heightMm * k - 1);
      canvas.drawRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = ZmFixed.printInk.withAlpha(0x40));
      // page number tag
      const fs = 11.0;
      final tp = TextPainter(
        text: TextSpan(text: '${cell.page}', style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: fs, color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      final tw = tp.width + fs * 0.9;
      final tx = cell.xMm * k + 4;
      final ty = cell.rotation == 180 ? (cell.yMm + cell.heightMm) * k - fs * 1.6 - 4 : cell.yMm * k + 4;
      canvas.drawRect(Rect.fromLTWH(tx, ty, tw, fs * 1.6), Paint()..color = ZmFixed.printInk.withAlpha(0xD1));
      tp.paint(canvas, Offset(tx + fs * 0.45, ty + (fs * 1.6 - tp.height) / 2));
    }
    final cut = Paint()
      ..color = Zm.cut
      ..strokeWidth = 2;
    for (final mark in side.marks) {
      final a = Offset(mark.x1Mm * k, mark.y1Mm * k);
      final b = Offset(mark.x2Mm * k, mark.y2Mm * k);
      final len = (b - a).distance;
      final dir = (b - a) / len;
      for (var d = 0.0; d < len; d += 10) {
        canvas.drawLine(a + dir * d, a + dir * math.min(d + 6, len), cut);
      }
    }
  }

  @override
  bool shouldRepaint(SheetPainter old) => !identical(old.zine, zine) || old.sideIndex != sideIndex;
}
