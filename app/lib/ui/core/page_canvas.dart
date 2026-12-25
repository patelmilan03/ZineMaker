// One zine page drawn live by the shared renderer (D2c): the editor, the
// thumbnails, the carousel covers and the 3D preview all use this.

import 'package:flutter/widgets.dart';

import '../../domain/core/model.dart';
import '../../platform/images/preview_cache.dart';
import '../../platform/render/render.dart';

class PagePainter extends CustomPainter {
  PagePainter({
    required this.zine,
    required this.page,
    required this.previews,
    this.target = RenderTarget.screen,
    this.test = false,
    this.onInfo,
  }) : super(repaint: previews);

  final Zine zine;
  final int page;
  final PreviewCache previews;
  final RenderTarget target;
  final bool test;
  final void Function(DrawInfo info)? onInfo;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / zinePageSize(zine).widthMm;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final info = drawPage(canvas, zine, page, k: k, target: target, getImage: previews.peek, test: test);
    canvas.restore();
    onInfo?.call(info);
  }

  @override
  bool shouldRepaint(PagePainter old) =>
      !identical(old.zine, zine) || old.page != page || old.target != target || old.test != test;
}

/// A page at the width it is given, with the page's aspect ratio.
class PageCanvas extends StatelessWidget {
  const PageCanvas({
    super.key,
    required this.zine,
    required this.page,
    required this.previews,
    this.target = RenderTarget.screen,
    this.test = false,
  });

  final Zine zine;
  final int page;
  final PreviewCache previews;
  final RenderTarget target;
  final bool test;

  @override
  Widget build(BuildContext context) {
    final s = zinePageSize(zine);
    return AspectRatio(
      aspectRatio: s.widthMm / s.heightMm,
      child: RepaintBoundary(
        child: CustomPaint(painter: PagePainter(zine: zine, page: page, previews: previews, target: target, test: test)),
      ),
    );
  }
}

/// The soft shade where a page bends into the fold.
class PageFold extends StatelessWidget {
  const PageFold({super.key, required this.left});

  /// The fold is on the page's left edge.
  final bool left;

  @override
  Widget build(BuildContext context) => Align(
        alignment: left ? Alignment.centerLeft : Alignment.centerRight,
        child: SizedBox(
          width: 13,
          height: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: left ? Alignment.centerLeft : Alignment.centerRight,
                end: left ? Alignment.centerRight : Alignment.centerLeft,
                colors: const [Color(0x29000000), Color(0x00000000)],
              ),
            ),
          ),
        ),
      );
}
