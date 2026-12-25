// The open book in the editor: two pages side by side, turned with a swipe or
// the buttons below. A tap picks what is there; a drag moves the photo or box.

import 'dart:math' as math;

import 'package:flutter/material.dart' hide TextField;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/decor.dart';
import '../../../domain/core/items.dart';
import '../../../domain/core/layout.dart';
import '../../../domain/core/model.dart';
import '../../../platform/render/decor.dart' show drawStroke;
import '../../../platform/render/render.dart' show pageTextLayout;
import '../../core/app_providers.dart';
import '../../core/page_canvas.dart';
import '../../core/page_grid.dart' show pageName;
import '../../core/page_turn.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../view_models/editor_controller.dart';

class EditorStage extends StatelessWidget {
  const EditorStage({
    super.key,
    required this.controller,
    required this.busyPage,
    required this.onPick,
    required this.pager,
    required this.zoom,
    required this.onZoom,
  });

  final EditorController controller;

  /// The page a photo is being added to.
  final int? busyPage;
  final Future<void> Function(int page, [String? itemId]) onPick;

  /// Shows the buttons that turn pages.
  final bool pager;

  /// One page across the screen instead of both.
  final bool zoom;
  final VoidCallback onZoom;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final size = zinePageSize(c.zine);
    final aspect = size.widthMm / size.heightMm;
    final dpi = c.photoDpi;
    return Column(children: [
      if (dpi != null && dpiStatus(dpi) != DpiStatus.ok) _Warning('Only ${dpi.round()} dots per inch. This will print soft.'),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          const tag = 32.0;
          final roomH = (box.maxHeight - tag - 12).clamp(60.0, double.infinity);
          final roomW = (box.maxWidth - 24).clamp(80.0, double.infinity);
          // Every page is drawn at the spread page size (#77), so a turn never
          // rescales. A lone cover sits in its half of the open book and the
          // book slides to centre it.
          final pw = (zoom ? roomW - 16 : roomW / 2).clamp(0.0, roomH * aspect).floorToDouble();
          final ph = (pw / aspect).floorToDouble();
          Widget spread(BuildContext context, int i) {
            final pages = c.spreads[i];
            final single = pages.length == 1;
            return Center(
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (single && i == 0) SizedBox(width: pw),
                for (final p in pages)
                  _PageView(key: ValueKey('page-$p'), controller: c, page: p, width: pw, height: ph, busy: busyPage == p, onPick: onPick),
                if (single && i != 0) SizedBox(width: pw),
              ]),
            );
          }

          final pages = c.spreads[c.spreadIndex];
          final alone = pages.length == 1;
          final onRight = alone ? c.spreadIndex == 0 : c.selected == pages.last;
          final shift = alone || zoom ? (onRight ? -pw / 2 : pw / 2) : 0.0;
          return ClipRect(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: shift),
              duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 420),
              curve: Curves.easeInOutCubic,
              builder: (context, dx, child) => Transform.translate(offset: Offset(dx, tag / 2), child: child),
              child: OverflowBox(
                maxWidth: pw * 2 + 24,
                minWidth: pw * 2 + 24,
                child: PageTurn(
                  key: const Key('editor-page-turn'),
                  index: c.spreadIndex,
                  count: c.spreads.length,
                  onChanged: c.goSpread,
                  builder: spread,
                ),
              ),
            ),
          );
        }),
      ),
      if (pager) _pager(context),
    ]);
  }

  Widget _pager(BuildContext context) {
    final c = controller;
    final i = c.spreadIndex, last = c.spreads.length - 1;
    final pages = c.spreads[i];
    final where = pages.length > 1 ? 'pages ${pages.first} and ${pages.last}' : (i == 0 ? 'the front cover' : 'the back cover');
    Widget turn(String key, String label, VoidCallback? go) => Expanded(
          child: Opacity(
            opacity: go == null ? 0.4 : 1,
            child: DecoratedBox(
              decoration: BoxDecoration(border: Border.all(color: Zm.onEd, width: Zm.borderWidth)),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: Key(key),
                  onTap: go,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(child: Text(label, textAlign: TextAlign.center, style: zmItemTitle.copyWith(fontSize: 16, color: Zm.onEd))),
                  ),
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      child: Column(children: [
        Row(children: [
          turn('prev-spread', 'Turn back', i > 0 ? () => c.goSpread(i - 1) : null),
          Expanded(
            child: ExcludeSemantics(
              child: Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                for (var k = 0; k <= last; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: k == i ? 20 : 8,
                    height: 8,
                    color: k == i ? Zm.action : Zm.edPale.withValues(alpha: 0.5),
                  ),
              ]),
            ),
          ),
          turn('next-spread', 'Turn page', i < last ? () => c.goSpread(i + 1) : null),
        ]),
        // As high as its longest text on every spread, so the book doesn't
        // shift between a cover and an open spread.
        Stack(alignment: Alignment.center, children: [
          ExcludeSemantics(child: IgnorePointer(child: Visibility.maintain(visible: false, child: _where('Spread ${last + 1} of ${last + 1}, pages ${last * 2 - 2} and ${last * 2 - 1}', link: 'Show both pages')))),
          _where('Spread ${i + 1} of ${last + 1}, $where', link: pages.length > 1 || zoom ? (zoom ? 'Show both pages' : 'Zoom in') : null),
        ]),
      ]),
    );
  }

  Widget _where(String text, {String? link}) => Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
        Semantics(liveRegion: true, child: Text(text, textAlign: TextAlign.center, style: zmSub.copyWith(color: Zm.edPale))),
        if (link != null) LinkButton(label: link, color: Zm.onEd, onPressed: onZoom),
      ]);
}

class _Warning extends StatelessWidget {
  const _Warning(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          color: Zm.lemon,
          margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            ZmIcon('warn', size: 20, color: Zm.onLemon),
            const SizedBox(width: 8),
            Flexible(child: Text(text, style: zmLabel.copyWith(fontWeight: FontWeight.w600, color: Zm.onLemon))),
          ]),
        ),
      );
}

class _PageView extends ConsumerStatefulWidget {
  const _PageView({
    super.key,
    required this.controller,
    required this.page,
    required this.width,
    required this.height,
    required this.busy,
    required this.onPick,
  });

  final EditorController controller;
  final int page;
  final double width;
  final double height;
  final bool busy;
  final Future<void> Function(int page, [String? itemId]) onPick;

  @override
  ConsumerState<_PageView> createState() => _PageViewState();
}

class _PageViewState extends ConsumerState<_PageView> {
  Offset? _start;
  Photo? _startPhoto;
  PageItem? _startItem;
  Sticker? _startSticker;

  /// The place of the photo layout whose photo is being moved.
  PageItem? _startPlace;

  /// The line being drawn, and the finger that draws it.
  List<double>? _line;
  int? _drawingFinger;
  bool _rubbed = false;
  bool _resizing = false;
  bool _moved = false;

  /// Centre guide lines showing while a box is dragged.
  ({bool vertical, bool horizontal}) _guides = (vertical: false, horizontal: false);

  /// How close (in screen pixels) a dragged box must get to the centre to snap.
  static const _snapPx = 7.0;

  /// A point on the page as fractions of it.
  Offset _frac(Offset local) => Offset(local.dx / widget.width, local.dy / widget.height);

  /// The item under [local]; `resize` when it is on the selected item's corner.
  ({PageItem item, bool resize})? _hit(Offset local) {
    final items = c.zine.pages[widget.page - 1].items;
    final sel = c.selected == widget.page ? c.item : null;
    final f = _frac(local);
    if (sel != null) {
      final corner = Offset((sel.x + sel.w) * widget.width, (sel.y + sel.h) * widget.height);
      if ((local - corner).distance <= 30) return (item: sel, resize: true);
    }
    final it = itemAt(items, f.dx, f.dy);
    return it == null ? null : (item: it, resize: false);
  }

  /// [hit] when that box is the selected one, and so can be moved.
  ({PageItem item, bool resize})? _picked(({PageItem item, bool resize})? hit) =>
      hit != null && c.selected == widget.page && c.item?.id == hit.item.id ? hit : null;

  EditorController get c => widget.controller;
  Photo? get _photo => c.zine.pages[widget.page - 1].photo;

  Box _boxFor(Photo photo) {
    final s = zinePageSize(c.zine);
    final place = _startPlace;
    final slot = place != null ? contentBox(place, s.widthMm, s.heightMm) : boxesOf(c.zine, widget.page).photo!;
    return photo.mode == PhotoMode.fit ? fitInnerBox(slot) : slot;
  }

  double get _aspect => widget.width / widget.height;

  /// The sticker under [local].
  Sticker? _stickerHit(Offset local) {
    final f = _frac(local);
    return stickerAt(c.zine.pages[widget.page - 1].stickers, f.dx, f.dy, _aspect, slop: 8 / widget.width);
  }

  /// The selected sticker, when a finger on [local] moves it.
  Sticker? _pickedSticker(Offset local) {
    final s = c.selected == widget.page ? c.sticker : null;
    final f = _frac(local);
    return s == null ? null : stickerAt([s], f.dx, f.dy, _aspect, slop: 14 / widget.width, solid: true);
  }

  // ---------------------------------------------------------------- drawing

  bool get _drawing => c.tray == Tray.draw;

  void _drawDown(PointerDownEvent d) {
    if (_drawingFinger != null) return;
    // The first touch on the other page only goes there.
    if (c.selected != widget.page) return c.select(widget.page);
    _drawingFinger = d.pointer;
    _rubbed = false;
    if (c.pen.tool == null) {
      _rub(d.localPosition);
    } else {
      setState(() => _line = _point(d.localPosition));
    }
  }

  List<double> _point(Offset local) {
    final f = _frac(local);
    double short(double v) => (v * 10000).roundToDouble() / 10000;
    return [short(f.dx), short(f.dy)];
  }

  void _rub(Offset local) {
    final f = _frac(local);
    if (c.rubOut(widget.page, f.dx, f.dy)) _rubbed = true;
  }

  void _drawMove(PointerMoveEvent d) {
    if (d.pointer != _drawingFinger) return;
    final line = _line;
    if (line == null) return _rub(d.localPosition);
    final last = Offset(line[line.length - 2] * widget.width, line.last * widget.height);
    if ((d.localPosition - last).distance < strokeStep * widget.width) return;
    setState(() => _line = [...line, ..._point(d.localPosition)]);
  }

  void _drawUp(PointerEvent d) {
    if (d.pointer != _drawingFinger) return;
    _drawingFinger = null;
    final line = _line, pen = c.pen;
    if (line != null) {
      setState(() => _line = null);
      if (pen.tool != null) c.addStroke(widget.page, Stroke(tool: pen.tool!, color: pen.color, width: pen.width, points: line));
    } else if (_rubbed) {
      c.endLive();
    }
  }

  /// A tap opens the tools of what is there: a box, the photo, the words or
  /// the page. An empty photo space asks for a photo; words tapped again open
  /// for writing.
  void _tap(Offset local) {
    if (_drawing) return;
    final p = widget.page;
    final sticker = _stickerHit(local);
    if (sticker != null) return c.selectSticker(p, sticker.id);
    final hit = _hit(local);
    if (hit != null) {
      final again = p == c.selected && c.item?.id == hit.item.id;
      c.selectItem(p, hit.item.id);
      if (hit.item.kind == ItemKind.photo) {
        if (hit.item.photo == null) widget.onPick(p, hit.item.id);
      } else if (again || hit.item.text.isEmpty) {
        c.openTray(Tray.write);
      }
      return;
    }
    final was = p == c.selected && c.item == null ? c.tab : null;
    c.selectItem(p, null);
    final region = _region(_frac(local));
    c.setTab(region);
    if (region == EditorTab.photo) _photo == null ? widget.onPick(p) : c.pickPhoto();
    if (region == EditorTab.text && (was == EditorTab.text || c.textOf(c.wordsField(p)!).isEmpty)) c.openTray(Tray.write);
  }

  /// What sits at [f], a point given as fractions of the page.
  EditorTab _region(Offset f) {
    final p = widget.page;
    final s = zinePageSize(c.zine);
    final boxes = boxesOf(c.zine, p);
    bool inside(Box? b) {
      if (b == null) return false;
      final x = f.dx * s.widthMm, y = f.dy * s.heightMm;
      return x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;
    }

    final words = switch (c.wordsField(p)) {
      TextField.title => pageTextLayout(c.zine, p)?.label ?? boxes.title,
      TextField.caption => boxes.caption,
      TextField.body => boxes.full,
      TextField.backText => boxes.back,
      null => null,
    };
    if (inside(words)) return EditorTab.text;
    return inside(boxes.photo) ? EditorTab.photo : EditorTab.page;
  }

  /// The photo is there and loaded, so two fingers can zoom it.
  bool get _hasPhoto => c.photoCapable(widget.page) && _photo != null && ref.read(appServicesProvider).previews.peek(_photo!.imageId) != null;

  @override
  Widget build(BuildContext context) {
    final previews = ref.read(appServicesProvider).previews;
    final selected = c.selected == widget.page;
    final editing = c.editing(widget.page);
    // A photo across both pages is edited as one: no frame along the fold.
    final across = isSpanSpread(c.zine, widget.page);
    final onLeft = widget.page.isEven;
    final boxed = selected ? c.item : null;
    final frame = BorderSide(color: Zm.action, width: 4);
    return Semantics(
      button: true,
      selected: selected,
      label: '${pageName(c.zine, widget.page)}, ${pageRole(c.zine, widget.page).name} page${selected ? ', selected' : ''}',
      child: Listener(
        // A finger on what was tapped before moves it; anywhere else a swipe
        // turns the page.
        onPointerDown: (d) {
          if (_drawing) {
            PageTurn.blockSwipe(context);
            return _drawDown(d);
          }
          if (c.photoMoves(widget.page) || _pickedSticker(d.localPosition) != null || _picked(_hit(d.localPosition)) != null) {
            PageTurn.blockSwipe(context);
          }
        },
        onPointerMove: _drawMove,
        onPointerUp: _drawUp,
        onPointerCancel: _drawUp,
        child: GestureDetector(
        onTapUp: (d) => _tap(d.localPosition),
        onScaleStart: (d) {
          _start = null;
          if (_drawing) return;
          // Where the finger went down, before the drag slop.
          final two = d.pointerCount >= 2;
          final onSticker = _pickedSticker(d.localFocalPoint);
          final hit = _hit(d.localFocalPoint);
          final picked = _picked(hit);
          // Two fingers rarely fit on a small sticker, so they needn't be on it.
          _startSticker = onSticker ?? (two && selected ? c.sticker : null);
          final inPlace = hit != null && c.placeInLayout(widget.page, hit.item);
          _startPlace = inPlace && (picked != null || two) ? hit.item : null;
          _startItem = _startSticker == null && !inPlace ? picked?.item : null;
          _resizing = _startItem != null && picked!.resize;
          _start = d.focalPoint;
          _startPhoto = inPlace ? _startPlace?.photo : _photo;
          _moved = false;
        },
        onScaleUpdate: (d) {
          final sticker = _startSticker;
          if (sticker != null && _start != null) {
            final delta = d.focalPoint - _start!;
            if (!_moved && delta.distance < 5 && d.pointerCount < 2) return;
            _moved = true;
            final pinched = d.pointerCount < 2 ? sticker : pinchSticker(sticker, d.scale, d.rotation * 180 / math.pi);
            c.updateSticker((_) => moveSticker(pinched, delta.dx / widget.width, delta.dy / widget.height), live: true);
            return;
          }
          final item = _startItem;
          if (item != null && _start != null) {
            final delta = d.focalPoint - _start!;
            if (!_moved && delta.distance < 5) return;
            _moved = true;
            c.selectItem(widget.page, item.id);
            final move = _resizing ? resizeFrac : moveFrac;
            var next = move(item.frac, delta.dx / widget.width, delta.dy / widget.height, inside: !item.unbound);
            if (!_resizing) {
              final snap = snapToCentre(next, _snapPx / widget.width, _snapPx / widget.height);
              next = snap.frac;
              setState(() => _guides = (vertical: snap.vertical, horizontal: snap.horizontal));
            }
            c.updateItem((it) => it.copyWith(frac: next, clearSlot: true), live: true);
            return;
          }
          final start = _start, p0 = _startPhoto;
          final place = _startPlace;
          if (start == null || p0 == null || (place == null && !_hasPhoto)) return;
          if (d.pointerCount < 2 && place == null && !c.photoMoves(widget.page)) return;
          if (!_moved && (d.focalPoint - start).distance < 5 && d.scale == 1) return;
          _moved = true;
          final mmPerPx = zinePageSize(c.zine).widthMm / widget.width;
          final box = _boxFor(p0);
          final dx = d.focalPoint.dx - start.dx;
          final dy = d.focalPoint.dy - start.dy;
          final moved = p0.copyWith(
            panX: p0.panX + (dx * mmPerPx) / box.w,
            panY: p0.panY + (dy * mmPerPx) / box.h,
            zoom: c.clampZoom(p0.zoom * d.scale),
          );
          if (place != null) {
            c.selectItem(widget.page, place.id);
            c.updateItem((it) => it.copyWith(photo: moved), live: true);
          } else {
            c.livePhoto((_) => moved, page: widget.page);
          }
        },
        onScaleEnd: (_) {
          if (_moved) c.endLive();
          if (_moved && _startItem == null && _startSticker == null && _startPlace == null && c.tray != Tray.crop) {
            c.setTab(EditorTab.photo);
            c.pickPhoto();
            c.openTray(Tray.crop);
          }
          _start = null;
          _startPhoto = null;
          _startItem = null;
          _startSticker = null;
          _startPlace = null;
          _moved = false;
          if (_guides.vertical || _guides.horizontal) setState(() => _guides = (vertical: false, horizontal: false));
        },
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
            DecoratedBox(decoration: BoxDecoration(boxShadow: Zm.paperShadow)),
            RepaintBoundary(
              child: CustomPaint(painter: PagePainter(zine: c.zine, page: widget.page, previews: previews)),
            ),
            // The fold between two facing pages.
            if (widget.page > 1 && widget.page < c.zine.pageCount) IgnorePointer(child: PageFold(left: widget.page.isOdd)),
            if (_guides.vertical || _guides.horizontal)
              IgnorePointer(child: CustomPaint(key: const Key('snap-guides'), painter: _SnapGuides(_guides.vertical, _guides.horizontal))),
            if (_line != null)
              IgnorePointer(
                child: ClipRect(child: CustomPaint(painter: _LinePainter(Stroke(tool: c.pen.tool ?? StrokeTool.pen, color: c.pen.color, width: c.pen.width, points: _line!)))),
              ),
            if (boxed != null) IgnorePointer(child: CustomPaint(painter: _ItemFrame(boxed, grip: !c.inLayout))),
            if (selected && c.sticker != null) IgnorePointer(child: CustomPaint(key: const Key('sticker-frame'), painter: _StickerFrame(c.sticker!))),
            if (c.photoMoves(widget.page))
              IgnorePointer(child: CustomPaint(key: const Key('photo-picked'), painter: _PhotoFrame(boxesOf(c.zine, widget.page).photo!, zinePageSize(c.zine).widthMm, fold: !across ? null : (onLeft ? AxisDirection.right : AxisDirection.left)))),
            if (editing)
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: frame,
                      bottom: frame,
                      left: across && !onLeft ? BorderSide.none : frame,
                      right: across && onLeft ? BorderSide.none : frame,
                    ),
                  ),
                ),
              ),
            if (across ? editing && onLeft : selected)
              Positioned(
                left: 0,
                bottom: widget.height,
                child: ExcludeSemantics(
                  child: Container(
                    color: Zm.action,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text(
                      across
                          ? 'Editing pages ${widget.page} and ${widget.page + 1}'
                          : widget.page > 1 && widget.page < c.zine.pageCount ? 'Editing page ${widget.page}' : pageName(c.zine, widget.page),
                      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
                      style: zmLabel.copyWith(fontSize: 14, color: Zm.onAction),
                    ),
                  ),
                ),
              ),
            if (widget.busy)
              ColoredBox(
                color: ZmFixed.zinePaper.withAlpha(0xDB),
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3, color: Zm.ink)),
                    const SizedBox(height: 8),
                    Text('Adding photo', style: zmItemTitle),
                  ]),
                ),
              ),
          ]),
        ),
      ),
      ),
    );
  }
}

/// Faint centre lines while a dragged box sits on the page's centre (never printed).
class _SnapGuides extends CustomPainter {
  const _SnapGuides(this.vertical, this.horizontal);
  final bool vertical, horizontal;

  @override
  void paint(Canvas canvas, Size size) {
    void line(Offset a, Offset b) {
      canvas.drawLine(a, b, Paint()..color = const Color(0x99FFFFFF)..strokeWidth = 3);
      canvas.drawLine(a, b, Paint()..color = Zm.select..strokeWidth = 1.5);
    }

    if (vertical) line(Offset(size.width / 2, 0), Offset(size.width / 2, size.height));
    if (horizontal) line(Offset(0, size.height / 2), Offset(size.width, size.height / 2));
  }

  @override
  bool shouldRepaint(_SnapGuides old) => old.vertical != vertical || old.horizontal != horizontal;
}

/// The line under the finger, before it is on the page.
class _LinePainter extends CustomPainter {
  const _LinePainter(this.line);
  final Stroke line;

  @override
  void paint(Canvas canvas, Size size) => drawStroke(canvas, line, size.width, size.height, 1);

  @override
  bool shouldRepaint(_LinePainter old) => true;
}

/// The outline around the selected sticker, turned with it (never printed).
class _StickerFrame extends CustomPainter {
  const _StickerFrame(this.sticker);
  final Sticker sticker;

  @override
  void paint(Canvas canvas, Size size) {
    final s = sticker;
    canvas.translate((s.x + s.w / 2) * size.width, (s.y + s.h / 2) * size.height);
    canvas.rotate(s.rotation * math.pi / 180);
    final rect = Rect.fromCenter(center: Offset.zero, width: s.w * size.width + 8, height: s.h * size.height + 8);
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas.drawRect(rect, stroke..strokeWidth = 4..color = Colors.white);
    canvas.drawRect(rect, stroke..strokeWidth = 2..color = Zm.select);
  }

  @override
  bool shouldRepaint(_StickerFrame old) => old.sticker != sticker;
}

/// The outline around the selected item, with its resize handle unless its
/// place is fixed (never printed).
class _ItemFrame extends CustomPainter {
  const _ItemFrame(this.item, {this.grip = true});
  final PageItem item;
  final bool grip;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(item.x * size.width, item.y * size.height, item.w * size.width, item.h * size.height);
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas.drawRect(rect, stroke..strokeWidth = 4..color = Colors.white);
    canvas.drawRect(rect, stroke..strokeWidth = 2..color = Zm.select);
    if (!grip) return;
    final handle = Rect.fromCenter(center: rect.bottomRight, width: 20, height: 20);
    canvas.drawRect(handle, Paint()..color = Colors.white);
    canvas.drawRect(handle.deflate(1.5), stroke..strokeWidth = 3..color = Zm.select);
  }

  @override
  bool shouldRepaint(_ItemFrame old) => old.item != item || old.grip != grip;
}

/// The outline around the photo while a finger moves it.
class _PhotoFrame extends CustomPainter {
  const _PhotoFrame(this.slot, this.pageWidthMm, {this.fold});

  /// The side on which the photo goes on over the fold.
  final AxisDirection? fold;
  final Box slot;
  final double pageWidthMm;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / pageWidthMm;
    // Inside the frame of the selected page, also for a full page photo.
    final rect = Rect.fromLTWH(slot.x * k, slot.y * k, slot.w * k, slot.h * k).intersect(Rect.fromLTRB(
      fold == AxisDirection.left ? -20 : 6,
      6,
      size.width + (fold == AxisDirection.right ? 20 : -6),
      size.height - 6,
    ));
    canvas.clipRect(Offset.zero & size);
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas.drawRect(rect, stroke..strokeWidth = 4..color = Colors.white);
    canvas.drawRect(rect, stroke..strokeWidth = 2..color = Zm.select);
  }

  @override
  bool shouldRepaint(_PhotoFrame old) => old.fold != fold || old.slot != slot || old.pageWidthMm != pageWidthMm;
}
