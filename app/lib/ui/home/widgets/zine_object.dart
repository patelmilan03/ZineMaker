// A zine drawn as a physical object for the carousel (the demo's zine3d.js
// and .zine3d CSS): cover, spine, page edges, shadow and dimming.

import 'package:flutter/material.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/render/render.dart';
import '../../core/page_canvas.dart';
import '../../core/theme.dart';

/// Booklet spines take the cover photo's colour, deepened; minis are paper.
Color spineColor(Zine zine, PreviewCache previews) {
  if (zine.format == ZineFormat.mini) return const Color(0xFFF2EFE7);
  final c = previews.averageColor(zine.pages.first.photo?.imageId);
  if (c == null) return const Color(0xFF8E8AA6);
  const k = 0.72;
  return Color.fromARGB(255, (c.r * k).round(), (c.g * k).round(), (c.b * k).round());
}

class ZineObject extends StatelessWidget {
  const ZineObject({super.key, required this.zine, required this.previews, this.dim = 0});

  final Zine zine;
  final PreviewCache previews;
  final double dim;

  @override
  Widget build(BuildContext context) {
    final mini = zine.format == ZineFormat.mini;
    final edge = mini ? 6.0 : 8.0;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      return Stack(clipBehavior: Clip.none, children: [
        // hard offset shadow, like the cards in the design file
        Positioned(
          left: 6,
          right: -6 - edge,
          top: 6,
          bottom: -6 - edge,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Zm.shadow,
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(3), right: Radius.circular(12)),
            ),
          ),
        ),
        // page block edges
        Positioned(right: -edge + 3, top: 5, bottom: 1, width: edge, child: const _Edges(vertical: true)),
        Positioned(left: 6, right: -2, bottom: -edge + 3, height: edge, child: const _Edges(vertical: false)),
        // cover
        Positioned.fill(
          child: ClipRRect(
            borderRadius: const BorderRadius.horizontal(left: Radius.circular(3), right: Radius.circular(12)),
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: Color(0xFFFBFAF6)),
              CustomPaint(painter: PagePainter(zine: zine, page: 1, previews: previews, target: RenderTarget.thumb)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment(-1, -0.2),
                    end: Alignment(1, 0.2),
                    colors: [Color(0x33FFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x12000000)],
                    stops: [0, 0.28, 0.7, 1],
                  ),
                ),
              ),
            ]),
          ),
        ),
        // spine
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: w * 0.055,
          child: ListenableBuilder(
            listenable: previews,
            builder: (context, _) => _Spine(color: spineColor(zine, previews), staples: !mini),
          ),
        ),
        // dimming for zines away from the centre
        if (dim > 0)
          Positioned(
            left: -6,
            right: -6,
            top: -6,
            bottom: -6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFF4C4A63).withValues(alpha: dim),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
      ]);
    });
  }
}

class _Spine extends StatelessWidget {
  const _Spine({required this.color, required this.staples});
  final Color color;
  final bool staples;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.horizontal(left: Radius.circular(3)),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0x38000000), Color(0x47FFFFFF), Color(0x1F000000)], stops: [0, 0.45, 1]),
          ),
          child: staples
              ? LayoutBuilder(
                  builder: (context, b) => Stack(children: [
                    for (final top in [true, false])
                      Positioned(
                        left: b.maxWidth * 0.3,
                        width: b.maxWidth * 0.4,
                        height: b.maxHeight * 0.07,
                        top: top ? b.maxHeight * 0.22 : null,
                        bottom: top ? null : b.maxHeight * 0.22,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(2),
                            gradient: const LinearGradient(colors: [Color(0xFFCFD0D6), Color(0xFFF7F7F9), Color(0xFFA9AAB3)]),
                            boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 1, offset: Offset(0, 1))],
                          ),
                        ),
                      ),
                  ]),
                )
              : null,
        ),
      );
}

class _Edges extends StatelessWidget {
  const _Edges({required this.vertical});
  final bool vertical;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: vertical
            ? const BorderRadius.horizontal(right: Radius.circular(11))
            : const BorderRadius.only(bottomLeft: Radius.circular(4), bottomRight: Radius.circular(11)),
        child: CustomPaint(painter: _StripesPainter(vertical)),
      );
}

class _StripesPainter extends CustomPainter {
  _StripesPainter(this.vertical);
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF8F6F0));
    final p = Paint()..color = const Color(0xFFD4CFC4);
    if (vertical) {
      for (var x = 1.0; x < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height), p);
      }
    } else {
      for (var y = 1.0; y < size.height; y += 2) {
        canvas.drawRect(Rect.fromLTWH(0, y, size.width, 1), p);
      }
    }
  }

  @override
  bool shouldRepaint(_StripesPainter old) => false;
}
