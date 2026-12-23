// The pages of a zine in a grid. Hold a page and drag it to change the order;
// the covers stay put. Also used to pick pages, without dragging.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../domain/core/model.dart';
import '../../platform/images/preview_cache.dart';
import 'page_canvas.dart';
import 'theme.dart';

String pageName(Zine z, int page) => page == 1 ? 'Front cover' : page == z.pageCount ? 'Back cover' : 'Page $page';

class PageGrid extends StatelessWidget {
  const PageGrid({super.key, required this.zine, required this.previews, this.onMove, this.onTap, this.picked});

  final Zine zine;
  final PreviewCache previews;

  /// Moves the page at the first number to the second.
  final void Function(int from, int to)? onMove;
  final void Function(int page)? onTap;

  /// Set when the grid picks pages: the others are dimmed.
  final Set<int>? picked;

  @override
  Widget build(BuildContext context) {
    final s = zinePageSize(zine);
    final aspect = s.widthMm / s.heightMm;
    return LayoutBuilder(builder: (context, box) {
      const gap = 11.0;
      final perRow = math.max(zine.pageCount > 12 ? 5 : 4, box.maxWidth ~/ 130);
      final w = ((box.maxWidth - gap * (perRow - 1)) / perRow).floorToDouble();
      return Wrap(spacing: gap, runSpacing: 14, children: [
        for (var p = 1; p <= zine.pageCount; p++) _tile(context, p, w, w / aspect),
      ]);
    });
  }

  Widget _tile(BuildContext context, int p, double w, double h) {
    final inner = p > 1 && p < zine.pageCount;
    final on = picked?.contains(p);
    final sheet = SizedBox(width: w, height: h, child: PageCanvas(zine: zine, page: p, previews: previews));
    Widget framed({bool target = false}) => Container(
          foregroundDecoration: on == true || target ? BoxDecoration(border: Border.all(color: Zm.action, width: 4)) : null,
          child: Opacity(opacity: on == false ? 0.5 : 1, child: sheet),
        );
    final name = pageName(zine, p);
    Widget tile({bool target = false}) => Column(mainAxisSize: MainAxisSize.min, children: [
          framed(target: target),
          const SizedBox(height: 6),
          SizedBox(
            width: w,
            child: Text(
              p == 1 ? 'Front' : p == zine.pageCount ? 'Back' : '$p',
              textAlign: TextAlign.center,
              style: zmSub.copyWith(color: Zm.onMat, fontWeight: FontWeight.w600),
            ),
          ),
        ]);
    final move = onMove;
    Widget child = tile();
    if (move != null && inner) {
      child = DragTarget<int>(
        onWillAcceptWithDetails: (d) => d.data != p,
        onAcceptWithDetails: (d) => move(d.data, p),
        builder: (context, over, _) => LongPressDraggable<int>(
          data: p,
          delay: const Duration(milliseconds: 180),
          feedback: DecoratedBox(decoration: BoxDecoration(boxShadow: Zm.paperShadow), child: Transform.scale(scale: 1.06, child: sheet)),
          childWhenDragging: Opacity(opacity: 0.35, child: tile()),
          child: tile(target: over.isNotEmpty),
        ),
      );
    }
    return Semantics(
      key: ValueKey('grid-$p'),
      button: onTap != null,
      selected: on,
      label: name,
      onTap: onTap == null ? null : () => onTap!(p),
      // The same move without dragging, for TalkBack and switch access.
      customSemanticsActions: move == null || !inner
          ? null
          : {
              if (p > 2) const CustomSemanticsAction(label: 'Move earlier'): () => move(p, p - 1),
              if (p < zine.pageCount - 1) const CustomSemanticsAction(label: 'Move later'): () => move(p, p + 1),
            },
      excludeSemantics: true,
      child: GestureDetector(onTap: onTap == null ? null : () => onTap!(p), child: child),
    );
  }
}
