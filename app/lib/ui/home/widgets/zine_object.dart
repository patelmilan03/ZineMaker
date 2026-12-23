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
  if (zine.format == ZineFormat.mini) return ZmFixed.zineSpine;
  final c = previews.averageColor(zine.pages.first.photo?.imageId);
  if (c == null) return ZmFixed.zineSpineMute;
  const k = 0.72;
  return Color.fromARGB(255, (c.r * k).round(), (c.g * k).round(), (c.b * k).round());
}

class ZineObject extends StatelessWidget {
  const ZineObject({super.key, required this.zine, required this.previews, this.dim = 0, this.photoId});

  final Zine zine;
  final PreviewCache previews;
  final double dim;

  /// A photo of the folded zine, shown instead of its drawn cover.
  final String? photoId;

  @override
  Widget build(BuildContext context) {
    final mini = zine.format == ZineFormat.mini;
    final edge = mini ? 6.0 : 8.0;
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      return Stack(clipBehavior: Clip.none, children: [
        // the soft shadow it throws on the mat
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [BoxShadow(color: Zm.shadow.withValues(alpha: 0.5), blurRadius: 30, offset: Offset(edge + 6, edge + 14))],
            ),
          ),
        ),
        // page block edges
        Positioned(right: -edge + 3, top: 5, bottom: 1, width: edge, child: const _Edges(vertical: true)),
        Positioned(left: 6, right: -2, bottom: -edge + 3, height: edge, child: const _Edges(vertical: false)),
        // cover
        Positioned.fill(
          child: ClipRRect(
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(2)),
            child: Stack(fit: StackFit.expand, children: [
              const ColoredBox(color: ZmFixed.zinePaper),
              if (photoId case final id?)
                PhotoFill(id: id, previews: previews)
              else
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
                color: ZmFixed.zineDim.withValues(alpha: dim),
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
                            gradient: const LinearGradient(colors: [ZmFixed.metalMid, ZmFixed.metalLight, ZmFixed.metalDark]),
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
  Widget build(BuildContext context) => CustomPaint(painter: _StripesPainter(vertical));
}

class _StripesPainter extends CustomPainter {
  _StripesPainter(this.vertical);
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = ZmFixed.zineStack);
    final p = Paint()..color = ZmFixed.zineStackLine;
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

/// A stored photo that covers its box.
class PhotoFill extends StatelessWidget {
  const PhotoFill({super.key, required this.id, required this.previews});

  final String id;
  final PreviewCache previews;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: previews,
        builder: (context, _) => RawImage(image: previews.peek(id)?.img, fit: BoxFit.cover),
      );
}
