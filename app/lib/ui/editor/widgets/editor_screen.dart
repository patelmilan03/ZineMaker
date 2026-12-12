// Editor: the spread on a stage, a contextual panel and a page strip (the
// demo's ui/editor.js), plus undo/redo (B5, D16b). State lives in
// EditorController; this file is layout and gestures.

import 'dart:async';

import 'package:flutter/material.dart' hide TextField;
import 'package:flutter/material.dart' as m show TextField;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/items.dart';
import '../../../domain/core/layout.dart';
import '../../../domain/core/model.dart';
import '../../../domain/core/rich_text.dart' show MarkFlag;
import '../../../platform/images/photo_import.dart';
import '../../../platform/render/render.dart' show pageTextLayout, RenderTarget;
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/background_widgets.dart';
import '../../core/page_canvas.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/page_turn.dart';
import '../../core/zm_widgets.dart';
import '../../tour/tour.dart';
import '../view_models/editor_controller.dart';
import 'photo_picker.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.zineId, this.initialPage = 1});

  final String zineId;
  final int initialPage;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> with WidgetsBindingObserver {
  EditorController? _c;
  final Set<int> _busyPages = {};
  bool _editingText = false;
  // Keeps the panel (and the focused text field in it) alive when the layout
  // changes around it as the keyboard opens; without it the field was rebuilt,
  // lost focus and the keyboard closed again (#63).
  final _panelKey = GlobalKey(debugLabel: 'editor-panel');

  // A text field has focus: hide the page strip (and stage on short screens)
  // while typing, and bring them back on unfocus.
  void _onFocus() {
    final w = FocusManager.instance.primaryFocus?.context?.widget;
    final editing = w is EditableText;
    if (editing != _editingText && mounted) setState(() => _editingText = editing);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_onFocus);
    final services = ref.read(appServicesProvider);
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(context).maybePop());
      return;
    }
    final c = EditorController(
      zine: zine,
      repo: services.repo,
      imageSize: services.previews.sizeOf,
      initialPage: widget.initialPage,
      onSaved: (z) => ref.read(libraryProvider.notifier).replaced(z),
    );
    _c = c;
    Tour.instance.editorPage = c.showPage;
    services.previews.load(imageIdsOf(zine));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) _c?.flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    FocusManager.instance.removeListener(_onFocus);
    final c = _c;
    if (c != null && Tour.instance.editorPage == c.showPage) Tour.instance.editorPage = null;
    if (c != null) {
      // Save and tidy unused photo files; undo history ends with this visit.
      unawaited(c.close().whenComplete(c.dispose));
    }
    super.dispose();
  }

  Future<void> _leave(void Function() go) async {
    await _c?.flush();
    if (mounted) go();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => PopScope(
        canPop: c.view == PanelView.page && c.item == null,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) c.setView(PanelView.page);
        },
        child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: ZmBackground(
          child: SafeArea(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.keyZ, control: true): c.undo,
                const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): c.redo,
                const SingleActivator(LogicalKeyboardKey.keyY, control: true): c.redo,
              },
              child: LayoutBuilder(builder: (context, box) {
                final wide = box.maxWidth >= 900;
                final header = _header(c, compact: box.maxWidth < 420);
                final stage = _Stage(controller: c, busyPages: _busyPages, onPick: _pick, compact: _editingText);
                // The Scaffold strips the keyboard inset from its body's
                // MediaQuery, so read it from above the Scaffold.
                final keyboard = MediaQuery.viewInsetsOf(this.context).bottom > 0;
                final panel = KeyedSubtree(key: _panelKey, child: _Panel(controller: c, onPick: _pick, typing: _editingText || keyboard));
                final strip = _Strip(controller: c, vertical: wide);
                if (wide) {
                  return Column(children: [
                    header,
                    Expanded(
                      child: Row(children: [
                        SizedBox(width: 140, child: TourTarget(id: 'strip', child: strip)),
                        Expanded(child: stage),
                        SizedBox(width: 340, child: Padding(padding: const EdgeInsets.fromLTRB(0, 0, 16, 16), child: panel)),
                      ]),
                    ),
                  ]);
                }
                if (box.maxWidth > box.maxHeight && box.maxWidth >= 560) {
                  // Phone in landscape: page strip, preview on the left, controls on the right
                  // (the web desktop layout, sized for a short screen).
                  final panelW = (box.maxWidth * 0.4).clamp(280.0, 380.0);
                  return Column(children: [
                    header,
                    Expanded(
                      child: Row(children: [
                        if (!keyboard) SizedBox(width: 124, child: TourTarget(id: 'strip', child: _Strip(controller: c, vertical: true))),
                        if (!keyboard) Expanded(child: stage),
                        SizedBox(
                          width: keyboard ? box.maxWidth : panelW,
                          child: Padding(padding: const EdgeInsets.fromLTRB(0, 0, 12, 8), child: panel),
                        ),
                      ]),
                    ),
                  ]);
                }
                return Column(children: [
                  header,
                  // The preview stays while typing (#74): it shrinks to share
                  // the space above the keyboard with the text controls.
                  Expanded(flex: keyboard ? 2 : 5, child: stage),
                  Flexible(flex: keyboard ? 3 : 4, child: panel),
                  if (!keyboard && !_editingText) SizedBox(height: 104, child: TourTarget(id: 'strip', child: strip)),
                ]);
              }),
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _header(EditorController c, {required bool compact}) {
    final status = switch (c.status) {
      SaveStatus.saving => 'Saving…',
      SaveStatus.error => 'Not saved',
      SaveStatus.saved => 'Saved',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      child: Row(children: [
        ZmIconButton(icon: 'back', label: 'Back to library', onPressed: () => _leave(() => Navigator.of(context).pop())),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(
              button: true,
              label: 'Rename ${c.zine.name}',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () async {
                  final v = await promptDialog(context,
                      title: 'Rename zine', label: 'Name in your library', value: c.zine.name, maxLength: textLimits.name);
                  if (v != null) c.rename(v);
                },
                child: Text(c.zine.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zmTitle.copyWith(fontSize: 18)),
              ),
            ),
            Semantics(
              liveRegion: true,
              button: true,
              hint: 'Change format',
              child: GestureDetector(
                key: const Key('format-label'),
                onTap: () async {
                  if (!sampleLayoutOrUpgrade(context, ref, c.zine)) return;
                  final choice = await pickFormat(context, ref, c.zine);
                  if (choice != null) c.changeFormat(choice.format, choice.pageCount);
                },
                child: Text(
                  compact ? '${formatLabelOf(c.zine)} · $status' : '${formatLabelOf(c.zine)} · ${c.zine.pageCount} pages · $status',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: zmSub,
                ),
              ),
            ),
          ]),
        ),
        ZmIconButton(key: const Key('undo'), icon: 'undo', label: 'Undo', size: 40, onPressed: c.canUndo ? c.undo : null),
        const SizedBox(width: 6),
        ZmIconButton(key: const Key('redo'), icon: 'redo', label: 'Redo', size: 40, onPressed: c.canRedo ? c.redo : null),
        const SizedBox(width: 6),
        TourTarget(id: 'editor-preview', child: ZmIconButton(
          icon: 'book',
          label: 'Preview in 3D',
          size: 40,
          onPressed: () => _leave(() => openPreview(context, c.zine.id, from: From.editor, page: c.selected)),
        )),
        const SizedBox(width: 6),
        compact
            ? ZmIconButton(icon: 'share', label: 'Export', size: 40, onPressed: () => _leave(() => openExport(context, c.zine.id)))
            : ZmButton(
                label: 'Export',
                icon: 'share',
                kind: ZmButtonKind.light,
                small: true,
                onPressed: () => _leave(() => openExport(context, c.zine.id)),
              ),
      ]),
    );
  }

  /// Picks a photo for the page, or for the added item [itemId].
  Future<void> _pick(int page, [String? itemId]) async {
    final c = _c!;
    final services = ref.read(appServicesProvider);
    final bytes = await pickPhotoBytes();
    if (bytes == null || !mounted) return;
    setState(() => _busyPages.add(page));
    try {
      final rec = await services.importer.importBytes(bytes, c.zine.id);
      await services.images.putImage(rec);
      await services.previews.load([rec.id]);
      if (itemId == null) {
        c.setPhoto(page, rec.id);
      } else {
        c.setItemPhoto(page, itemId, rec.id);
      }
    } on PhotoImportError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (e) {
      if (mounted) toast(context, 'Couldn’t add that photo.', error: true);
    } finally {
      if (mounted) setState(() => _busyPages.remove(page));
    }
  }
}

String pageLabel(Zine z, int p) => switch (pageRole(z, p)) {
      PageRole.cover => 'Front cover',
      PageRole.back => 'Back cover',
      _ => p == z.pageCount ? 'Back cover' : 'Page $p',
    };

// ---------------------------------------------------------------- stage

class _Stage extends ConsumerWidget {
  const _Stage({required this.controller, required this.busyPages, required this.onPick, this.compact = false});

  /// While typing: no hint row, so the page gets the little room there is.
  final bool compact;

  final EditorController controller;
  final Set<int> busyPages;
  final Future<void> Function(int page, [String? itemId]) onPick;

  String _hint() {
    final c = controller;
    if (c.photoCapable(c.selected)) {
      return c.page.photo != null ? 'Drag to move the photo · pinch to zoom' : 'Tap the empty slot to add a photo';
    }
    return 'Tap a page to edit it · swipe to turn pages';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = controller;
    final size = zinePageSize(c.zine);
    final aspect = size.widthMm / size.heightMm;
    return LayoutBuilder(builder: (context, box) {
      const pad = 12.0;
      final hintH = compact ? 0.0 : 44.0;
      final availW = (box.maxWidth - pad * 2).clamp(80.0, double.infinity);
      final availH = (box.maxHeight - pad * 2 - hintH).clamp(80.0, double.infinity);
      // Every page is drawn at the spread page size (#77). A lone cover sits
      // in its half of the open book (front on the right, back on the left)
      // and the whole stage slides to centre it, so a turn never rescales.
      final pw = (availW / 2).clamp(0.0, availH * aspect).floorToDouble();
      final ph = (pw / aspect).floorToDouble();
      Widget spread(BuildContext context, int i) {
        final pages = c.spreads[i];
        final single = pages.length == 1;
        return Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (single && i == 0) SizedBox(width: pw),
            for (final p in pages)
              _PageView(
                key: ValueKey('page-$p'),
                controller: c,
                page: p,
                width: pw,
                height: ph,
                busy: busyPages.contains(p),
                onPick: onPick,
              ),
            if (single && i != 0) SizedBox(width: pw),
          ]),
        );
      }
      final singleNow = c.spreads[c.spreadIndex].length == 1;
      final shift = !singleNow ? 0.0 : (c.spreadIndex == 0 ? -pw / 2 : pw / 2);

      return Column(children: [
        Expanded(
          // Swipe left/right to flip to the next/previous spread.
          child: TourTarget(id: 'spread', child: TweenAnimationBuilder<double>(
            tween: Tween(end: shift),
            duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 420),
            curve: Curves.easeInOutCubic,
            builder: (context, dx, child) => Transform.translate(offset: Offset(dx, 0), child: child),
            child: PageTurn(
              key: const Key('editor-page-turn'),
              index: c.spreadIndex,
              count: c.spreads.length,
              onChanged: c.goSpread,
              builder: spread,
            ),
          )),
        ),
        if (!compact) SizedBox(
          height: hintH,
          // Previous / next page buttons beside the hint, as well as swipe.
          child: Row(children: [
            ZmIconButton(
              key: const Key('prev-spread'),
              icon: 'back',
              label: 'Previous page',
              size: 36,
              onPressed: c.spreadIndex > 0 ? () => c.goSpread(c.spreadIndex - 1) : null,
            ),
            Expanded(child: Center(child: Text(_hint(), style: zmSub, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis))),
            ZmIconButton(
              key: const Key('next-spread'),
              icon: 'next',
              label: 'Next page',
              size: 36,
              onPressed: c.spreadIndex < c.spreads.length - 1 ? () => c.goSpread(c.spreadIndex + 1) : null,
            ),
          ]),
        ),
      ]);
    });
  }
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
  bool _resizing = false;
  bool _moved = false;

  /// Centre guide lines showing while a box is dragged.
  ({bool vertical, bool horizontal}) _guides = (vertical: false, horizontal: false);

  /// How close (in screen pixels) a dragged box must get to the centre to snap.
  static const _snapPx = 7.0;

  /// The page fraction under a point in the gesture detector: 1px margin and
  /// 3px border surround the canvas.
  Offset _frac(Offset local) => Offset((local.dx - 4) / (widget.width - 6), (local.dy - 4) / (widget.height - 6));

  /// The item under [local]; `resize` when it is on the selected item's corner.
  ({PageItem item, bool resize})? _hit(Offset local) {
    final items = c.zine.pages[widget.page - 1].items;
    final sel = c.selected == widget.page ? c.item : null;
    final f = _frac(local);
    if (sel != null) {
      final corner = Offset((sel.x + sel.w) * (widget.width - 6) + 4, (sel.y + sel.h) * (widget.height - 6) + 4);
      if ((local - corner).distance <= 30) return (item: sel, resize: true);
    }
    final it = itemAt(items, f.dx, f.dy);
    return it == null ? null : (item: it, resize: false);
  }

  EditorController get c => widget.controller;
  Photo? get _photo => c.zine.pages[widget.page - 1].photo;

  Box _boxFor(Photo photo) {
    final s = zinePageSize(c.zine);
    final slot = pageBoxes(pageRole(c.zine, widget.page), s.widthMm, s.heightMm, fullBleed: c.zine.pageFullBleed(widget.page)).photo!;
    return photo.mode == PhotoMode.fit ? fitInnerBox(slot) : slot;
  }

  /// A tap opens the view of what is there: a box, the photo, the words or the page.
  void _tap(Offset local) {
    final p = widget.page;
    final hit = _hit(local);
    if (hit != null) {
      c.selectItem(p, hit.item.id);
      if (hit.item.kind == ItemKind.photo && hit.item.photo == null) widget.onPick(p, hit.item.id);
      return;
    }
    final empty = c.photoCapable(p) && _photo == null;
    if (p != c.selected) c.select(p);
    final region = _region(_frac(local));
    c.setView(region == PanelView.photo && empty ? PanelView.page : region);
    if (empty && region == PanelView.photo) widget.onPick(p);
  }

  /// What sits at [f], a point given as fractions of the page.
  PanelView _region(Offset f) {
    final p = widget.page;
    final s = zinePageSize(c.zine);
    final boxes = pageBoxes(pageRole(c.zine, p), s.widthMm, s.heightMm, fullBleed: c.zine.pageFullBleed(p));
    bool inside(Box? b) {
      if (b == null) return false;
      final x = f.dx * s.widthMm, y = f.dy * s.heightMm;
      return x >= b.x && x <= b.x + b.w && y >= b.y && y <= b.y + b.h;
    }

    final words = switch (c.wordsField(p)) {
      TextField.title => boxes.title,
      TextField.caption => boxes.caption,
      TextField.body => boxes.full,
      TextField.backText => boxes.back,
      null => null,
    };
    if (inside(words)) return PanelView.text;
    return inside(boxes.photo) ? PanelView.photo : PanelView.page;
  }

  bool get _canMove => c.photoCapable(widget.page) && _photo != null && ref.read(appServicesProvider).previews.peek(_photo!.imageId) != null;

  @override
  Widget build(BuildContext context) {
    final previews = ref.read(appServicesProvider).previews;
    final selected = c.selected == widget.page;
    final photo = _photo;
    double? dpi;
    if (photo != null) {
      final src = previews.sizeOf(photo.imageId);
      final s = zinePageSize(c.zine);
      final slot = pageBoxes(pageRole(c.zine, widget.page), s.widthMm, s.heightMm, fullBleed: c.zine.pageFullBleed(widget.page)).photo;
      if (src != null && slot != null) dpi = resolvePhoto(slot, photo, src.w, src.h).dpi;
    }
    final st = dpi == null ? DpiStatus.ok : dpiStatus(dpi);
    return Semantics(
      button: true,
      selected: selected,
      label: '${pageLabel(c.zine, widget.page)}, ${pageRole(c.zine, widget.page).name} page${selected ? ', selected' : ''}',
      child: Listener(
        // A finger on a movable photo pans it; don't let it flip the page too.
        onPointerDown: (d) {
          if (_canMove || _hit(d.localPosition) != null) PageTurn.blockSwipe(context);
        },
        child: GestureDetector(
        onTapUp: (d) => _tap(d.localPosition),
        onScaleStart: (d) {
          // Where the finger went down, before the drag slop.
          final hit = _hit(d.localFocalPoint);
          _startItem = hit?.item;
          _resizing = hit?.resize ?? false;
          _start = d.focalPoint;
          _startPhoto = _photo;
          _moved = false;
        },
        onScaleUpdate: (d) {
          final item = _startItem;
          if (item != null && _start != null) {
            final delta = d.focalPoint - _start!;
            if (!_moved && delta.distance < 5) return;
            _moved = true;
            c.selectItem(widget.page, item.id);
            final move = _resizing ? resizeFrac : moveFrac;
            var next = move(item.frac, delta.dx / (widget.width - 6), delta.dy / (widget.height - 6), inside: !item.unbound);
            if (!_resizing) {
              final snap = snapToCentre(next, _snapPx / (widget.width - 6), _snapPx / (widget.height - 6));
              next = snap.frac;
              setState(() => _guides = (vertical: snap.vertical, horizontal: snap.horizontal));
            }
            c.updateItem((it) => it.copyWith(frac: next, clearSlot: true), live: true);
            return;
          }
          final start = _start, p0 = _startPhoto;
          if (start == null || p0 == null || !_canMove) return;
          if (!_moved && (d.focalPoint - start).distance < 5 && d.scale == 1) return;
          _moved = true;
          final mmPerPx = zinePageSize(c.zine).widthMm / widget.width;
          final box = _boxFor(p0);
          final dx = d.focalPoint.dx - start.dx;
          final dy = d.focalPoint.dy - start.dy;
          c.livePhoto(
            (_) => p0.copyWith(
              panX: p0.panX + (dx * mmPerPx) / box.w,
              panY: p0.panY + (dy * mmPerPx) / box.h,
              zoom: c.clampZoom(p0.zoom * d.scale),
            ),
            page: widget.page,
          );
        },
        onScaleEnd: (_) {
          if (_moved) c.endLive();
          if (_moved && _startItem == null && c.view != PanelView.photo) c.setView(PanelView.photo, tool: 'crop');
          _start = null;
          _startPhoto = null;
          _startItem = null;
          if (_guides.vertical || _guides.horizontal) setState(() => _guides = (vertical: false, horizontal: false));
        },
        child: Container(
          width: widget.width,
          height: widget.height,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            boxShadow: const [BoxShadow(color: Color(0x4D1C1932), blurRadius: 18, offset: Offset(0, 6))],
            border: Border.all(color: selected ? Colors.white : Colors.transparent, width: 3),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Stack(fit: StackFit.expand, children: [
            RepaintBoundary(
              child: CustomPaint(painter: PagePainter(zine: c.zine, page: widget.page, previews: previews)),
            ),
            if (_guides.vertical || _guides.horizontal)
              IgnorePointer(child: CustomPaint(key: const Key('snap-guides'), painter: _SnapGuides(_guides.vertical, _guides.horizontal))),
            if (selected && c.item != null) IgnorePointer(child: CustomPaint(painter: _ItemFrame(c.item!))),
            if (st != DpiStatus.ok)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: st == DpiStatus.low ? Zm.danger : Zm.warn, borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    st == DpiStatus.low ? 'Low res · ${dpi!.round()} DPI' : '${dpi!.round()} DPI',
                    style: TextStyle(
                        fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 12, color: st == DpiStatus.low ? Colors.white : Zm.warnInk),
                  ),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: -22,
              child: ExcludeSemantics(child: Text(pageLabel(c.zine, widget.page), textAlign: TextAlign.center, style: zmSub)),
            ),
            if (widget.busy)
              const ColoredBox(
                color: Color(0xDBFBFAF6),
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3, color: Zm.ink)),
                    SizedBox(height: 8),
                    Text('Adding photo…', style: zmItemTitle),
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
      canvas.drawLine(a, b, Paint()..color = Zm.ink.withValues(alpha: 0.45)..strokeWidth = 1);
    }

    if (vertical) line(Offset(size.width / 2, 0), Offset(size.width / 2, size.height));
    if (horizontal) line(Offset(0, size.height / 2), Offset(size.width, size.height / 2));
  }

  @override
  bool shouldRepaint(_SnapGuides old) => old.vertical != vertical || old.horizontal != horizontal;
}

/// The outline and resize handle around the selected item (never printed).
class _ItemFrame extends CustomPainter {
  const _ItemFrame(this.item);
  final PageItem item;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(item.x * size.width, item.y * size.height, item.w * size.width, item.h * size.height);
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas.drawRect(rect, stroke..strokeWidth = 3..color = Colors.white);
    canvas.drawRect(rect, stroke..strokeWidth = 1.5..color = Zm.ink);
    canvas.drawCircle(rect.bottomRight, 14, Paint()..color = Colors.white);
    canvas.drawCircle(rect.bottomRight, 12, Paint()..color = Zm.ink);
  }

  @override
  bool shouldRepaint(_ItemFrame old) => old.item != item;
}

// ---------------------------------------------------------------- panel
// One view at a time (#122): the page, or the thing tapped on it (its photo,
// its words or a box), or the background and whole-zine settings. Each view
// keeps its tools in one row along the bottom.

/// A button in the bottom row. [key] is what tests tap.
typedef _Tool = ({String id, String label, String icon, Key key, VoidCallback onTap});

const _words = {
  TextField.title: 'Cover title',
  TextField.caption: 'Caption',
  TextField.body: 'Page text',
  TextField.backText: 'Back cover line',
};

class _Panel extends ConsumerWidget {
  const _Panel({required this.controller, required this.onPick, this.typing = false});

  /// A text field has focus: only the controls above and around it stay (#74).
  final bool typing;

  final EditorController controller;
  final Future<void> Function(int page, [String? itemId]) onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = controller;
    final p = c.selected;
    final role = c.role;
    final item = c.item;
    final children = <Widget>[];
    final tools = <_Tool>[];
    var current = '';

    if (item != null) {
      current = _itemView(context, item, children, tools);
    } else {
      switch (c.view) {
        case PanelView.page:
          _pageView(context, ref, children, tools);
        case PanelView.photo:
          current = _photoView(children, tools);
        case PanelView.text:
          _textView(children);
        case PanelView.background:
          _backgroundView(context, ref, children);
        case PanelView.zine:
          _zineView(context, ref, children);
      }
    }

    return Container(
      decoration: const BoxDecoration(
        color: Zm.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22), bottom: Radius.circular(22)),
        boxShadow: [BoxShadow(color: Color(0x331C1932), blurRadius: 24, offset: Offset(0, -8))],
      ),
      margin: const EdgeInsets.only(top: 8),
      child: KeyedSubtree(
        key: const Key('item-panel'),
        child: Column(children: [
          Expanded(
            child: ListView(
              // Keyed by spread, not page: swapping sides moves the selection to the
              // partner page and the panel must keep its scroll position (#41).
              key: ValueKey('panel-${role == PageRole.cover || role == PageRole.back ? p : p ~/ 2}-${role.name}-${item?.id}-${c.view.name}-$current'),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              children: children,
            ),
          ),
          if (tools.isNotEmpty && !typing) _ToolRow(tools: tools, current: current),
        ]),
      ),
    );
  }

  String _pageTitle() => controller.selected == controller.zine.pageCount ? 'Back cover' : pageLabel(controller.zine, controller.selected);

  /// The back cover has no facing page, so there is nothing to swap there.
  bool get _hasSides =>
      (controller.role == PageRole.photo || controller.role == PageRole.text) && controller.selected != controller.zine.pageCount;

  static const _heading = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 18, color: Zm.ink);
  static const _subheading = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 13, color: Zm.ink2);

  /// The heading of a view below the page view, with the way back.
  Widget _viewHead(String title, String sub) {
    void back() => controller.setView(PanelView.page);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(children: [
        ZmIconButton(key: const Key('panel-back'), icon: 'back', label: 'Back to page settings', size: 36, ink: true, onPressed: back),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 8, children: [
            Text(title, style: _heading),
            Text(sub, style: _subheading),
          ]),
        ),
        LinkButton(key: const Key('panel-done'), label: 'Done', onPressed: back),
      ]),
    );
  }

  void _pageView(BuildContext context, WidgetRef ref, List<Widget> children, List<_Tool> tools) {
    final c = controller;
    final p = c.selected;
    final role = c.role;
    final last = p == c.zine.pageCount;
    final titles = switch (role) {
      PageRole.photo when last => ('Back cover', 'Page $p · photo page'),
      PageRole.cover => ('Front cover', 'Page 1 · photo and title'),
      PageRole.photo => ('Page $p', 'Photo page'),
      PageRole.text => ('Page $p', 'Text page'),
      PageRole.back => ('Back cover', 'Page $p · blank or a short line'),
    };
    children.addAll([
      Wrap(crossAxisAlignment: WrapCrossAlignment.end, spacing: 10, children: [
        Text(titles.$1, style: _heading),
        Text(titles.$2, style: _subheading),
      ]),
      const SizedBox(height: 14),
      if (role != PageRole.cover) ...[
        // Any inner page can be a photo page or a text page, whatever the layout;
        // the back cover can hold a photo too.
        TourTarget(id: 'page-kind', child: Segmented<PageRole>(
          label: 'This page holds',
          options: last
              ? const [SegOption(PageRole.photo, 'Photo'), SegOption(PageRole.back, 'Back cover')]
              : const [SegOption(PageRole.photo, 'Photo page'), SegOption(PageRole.text, 'Text page')],
          value: role,
          onChanged: (v) {
            if (v == role || !sampleLayoutOrUpgrade(context, ref, c.zine)) return;
            c.setPageKind(v);
          },
        )),
        const SizedBox(height: 14),
      ],
      if (role == PageRole.cover) ...[
        TourTarget(id: 'cover-title', child: _GuardedText(controller: c, field: TextField.title, label: 'Cover title', hint: 'Your zine’s title')),
        const SizedBox(height: 14),
      ],
      if (c.photoCapable(p)) ...[
        // Only as wide as the button, so the tour lights just that.
        Align(
          alignment: Alignment.centerLeft,
          child: TourTarget(
            id: 'photo',
            child: ZmButton(
              key: const Key('add-photo'),
              label: c.page.photo != null ? 'Replace photo' : 'Add photo',
              icon: 'imagePlus',
              kind: ZmButtonKind.secondary,
              small: true,
              onPressed: () => onPick(c.selected),
            ),
          ),
        ),
        const SizedBox(height: 14),
        TourTarget(id: 'full-bleed', child: _BleedControls(controller: c, isCover: role == PageRole.cover)),
      ] else if (role == PageRole.text)
        _TextControls(controller: c)
      else
        _BackControls(controller: c),
      if (!typing) ...[
        const SizedBox(height: 14),
        TourTarget(id: 'add-box', child: _AddBoxes(controller: c, onPick: onPick)),
      ],
    ]);
    void open(PanelView view) => c.setView(view);
    final field = c.wordsField(p);
    tools.addAll([
      if (c.photoCapable(p) && c.page.photo != null)
        (id: 'photo', label: 'Photo', icon: 'crop', key: const Key('open-photo'), onTap: () => open(PanelView.photo)),
      if (field != null)
        (id: 'text', label: field == TextField.title ? 'Title style' : 'Text style', icon: 'font', key: const Key('open-text'), onTap: () => open(PanelView.text)),
      (id: 'background', label: 'Background', icon: 'grid', key: const Key('open-background'), onTap: () => open(PanelView.background)),
      (id: 'zine', label: 'Whole zine', icon: 'book', key: const Key('open-zine'), onTap: () => open(PanelView.zine)),
    ]);
  }

  /// Tools that switch between groups of controls; returns the open one.
  String _switchers(List<(String, String, String)> list, List<_Tool> tools) {
    final on = list.any((t) => t.$1 == controller.tool) ? controller.tool : list.first.$1;
    tools.addAll([for (final (id, label, icon) in list) (id: id, label: label, icon: icon, key: Key('tool-$id'), onTap: () => controller.setTool(id))]);
    return on;
  }

  String _photoView(List<Widget> children, List<_Tool> tools) {
    final c = controller;
    final photo = c.page.photo;
    final has = photo != null;
    final ph = photo ?? newPhoto('');
    final on = _switchers(const [('crop', 'Crop', 'crop'), ('rotate', 'Rotate', 'rotR'), ('straighten', 'Straighten', 'straighten'), ('position', 'Position', 'move')], tools);
    final position = c.photoPosition();
    final Widget body = switch (on) {
      'rotate' => Row(children: [
          const Expanded(child: Text('Rotate', style: zmLabel)),
          ZmIconButton(icon: 'rotL', label: 'Rotate left 90°', ink: true, onPressed: () => c.quarterTurn(-1)),
          const SizedBox(width: 8),
          ZmIconButton(icon: 'rotR', label: 'Rotate right 90°', ink: true, onPressed: () => c.quarterTurn(1)),
        ]),
      'straighten' => LabeledSlider(
          label: 'Straighten',
          value: ph.fine,
          min: photoLimits.fineRotateMin,
          max: photoLimits.fineRotateMax,
          step: 0.5,
          format: (x) => '${x > 0 ? '+' : ''}${x == x.roundToDouble() ? x.round() : x}°',
          onChanged: (x) => c.livePhoto((p) => p.copyWith(fine: x)),
          onChangeEnd: (_) => c.endLive(),
        ),
      // Exact position on a 0 to 100 scale (50 is centred).
      'position' => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (position != null) ...[
            LabeledSlider(
              label: 'Left–right',
              value: position.x,
              min: 0,
              max: 100,
              step: 1,
              format: (v) => v.round().toString(),
              onChanged: (v) => c.setPhotoPosition(x: v),
              onChangeEnd: (_) => c.endLive(),
            ),
            LabeledSlider(
              label: 'Top–bottom',
              value: position.y,
              min: 0,
              max: 100,
              step: 1,
              format: (v) => v.round().toString(),
              onChanged: (v) => c.setPhotoPosition(y: v),
              onChangeEnd: (_) => c.endLive(),
            ),
          ],
          const Text('50 is centred; 0 and 100 are the edges of how far the photo can move at this zoom.', style: zmNoteInk),
        ]),
      _ => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!c.zine.pageFullBleed(c.selected)) ...[
            Segmented<PhotoMode>(
              label: 'Photo sizing',
              options: const [SegOption(PhotoMode.fill, 'Fill'), SegOption(PhotoMode.fit, 'Fit')],
              value: ph.mode,
              onChanged: c.setPhotoMode,
            ),
            const SizedBox(height: 6),
            Text(ph.mode == PhotoMode.fill ? 'Covers the slot; drag to choose the crop.' : 'Shows the whole photo with a paper border.', style: zmNoteInk),
          ],
          LabeledSlider(
            label: 'Zoom',
            value: ph.zoom,
            min: photoLimits.zoomMin,
            max: photoLimits.zoomMax,
            format: (x) => '${x.toStringAsFixed(2)}×',
            onChanged: (x) => c.livePhoto((p) => p.copyWith(zoom: x)),
            onChangeEnd: (_) => c.endLive(),
          ),
        ]),
    };
    children.addAll([
      _viewHead('Photo', _pageTitle()),
      Row(children: [
        ZmButton(
          key: const Key('add-photo'),
          label: has ? 'Replace photo' : 'Add photo',
          icon: 'imagePlus',
          kind: ZmButtonKind.secondary,
          small: true,
          onPressed: () => onPick(c.selected),
        ),
        if (has) ...[
          const SizedBox(width: 10),
          ZmIconButton(icon: 'trash', label: 'Remove photo', ink: true, onPressed: c.removePhoto),
          const Spacer(),
          LinkButton(label: 'Reset', onPressed: c.resetPhoto),
        ],
      ]),
      const SizedBox(height: 10),
      Opacity(opacity: has ? 1 : 0.45, child: IgnorePointer(ignoring: !has, child: body)),
      _DpiLine(controller: c),
    ]);
    return on;
  }

  void _textView(List<Widget> children) {
    final c = controller;
    final field = c.wordsField(c.selected)!;
    final (hint, lines) = switch (field) {
      TextField.title => ('Your zine’s title', 1),
      TextField.caption => ('A short line at the bottom of the page', 2),
      TextField.body => ('Write as much as the page holds', 3),
      TextField.backText => ('A date, a credit, a thank-you', 1),
    };
    children.addAll([
      _viewHead(_words[field]!, _pageTitle()),
      _GuardedText(key: ValueKey('styled-${field.name}'), controller: c, field: field, label: _words[field]!, hint: hint, lines: lines, styled: true),
      if (field == TextField.body) ...[
        const SizedBox(height: 10),
        Segmented<TextSize>(
          label: 'Text size',
          options: const [SegOption(TextSize.small, 'Small'), SegOption(TextSize.medium, 'Medium'), SegOption(TextSize.large, 'Large')],
          value: c.page.textSize,
          onChanged: c.setTextSize,
        ),
      ],
    ]);
  }

  void _backgroundView(BuildContext context, WidgetRef ref, List<Widget> children) {
    final c = controller;
    final lib = ref.watch(libraryProvider).value;
    final summary = zineBackgroundSummary(c.zine);
    children.addAll([
      _viewHead('Background', _pageTitle()),
      Segmented<PageBackground>(
        label: 'Background for this page',
        small: true,
        options: [
          const SegOption(PageBackground.inherit, 'Same as zine'),
          for (final o in patternOptions(lib, icons: false)) SegOption(PageBackground.parse(o.value.key), o.label, locked: o.locked),
        ],
        value: c.page.background,
        onChanged: (v) {
          final f = v.pattern == null ? null : background.patterns[v.pattern]!.feature;
          if (f != null && !allowOrUpgrade(context, ref, f)) return;
          c.setPageBackground(v);
        },
      ),
      const SizedBox(height: 8),
      Text('Same as zine follows the zine background ($summary). Plain shows no pattern on this page.', style: zmNoteInk),
      const SizedBox(height: 12),
      _NavRow(key: const Key('zine-background'), label: 'Zine background', value: summary, onTap: () => c.setView(PanelView.zine)),
    ]);
  }

  void _zineView(BuildContext context, WidgetRef ref, List<Widget> children) {
    final c = controller;
    final lib = ref.watch(libraryProvider).value;
    children.addAll([
      _viewHead('Whole zine', '${c.zine.pageCount} pages'),
      if (_hasSides) ...[
        const Text('Layout', style: zmLabel),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (feature, icon, label) in const [
            ('layout.change', 'layout', 'Change layout'),
            ('layout.swap', 'swap', 'Swap photo/text sides'),
            ('layout.swap', 'swap', 'Swap just this spread'),
            ('layout.custom', 'custom', 'Custom layout'),
          ])
            ZmChip(
              label: label,
              leading: ZmIcon(icon, size: 16, color: Zm.ink),
              selected: false,
              onLight: true,
              lockShown: !(lib?.isAllowed(feature) ?? false),
              locked: !(lib?.isAllowed(feature) ?? false),
              onPressed: () {
                if (!allowOrUpgrade(context, ref, feature)) return;
                if (!sampleLayoutOrUpgrade(context, ref, c.zine)) return;
                if (feature == 'layout.swap') {
                  final spreadOnly = label == 'Swap just this spread';
                  c.swapLayout(spreadOnly: spreadOnly);
                  toast(context, spreadOnly ? 'This spread’s sides swapped' : 'Photo and text sides swapped');
                } else {
                  toast(context, 'Coming soon');
                }
              },
            ),
        ]),
        const SizedBox(height: 16),
      ],
      ZineBackgroundSection(controller: c),
    ]);
  }

  /// One added box: its words or photo, and one tool row. Returns the open tool.
  String _itemView(BuildContext context, PageItem item, List<Widget> children, List<_Tool> tools) {
    final c = controller;
    final isText = item.kind == ItemKind.text;
    final on = _switchers(
      isText
          ? const [('type', 'Type', 'text'), ('font', 'Font', 'font'), ('colour', 'Colour', 'palette'), ('position', 'Position', 'move')]
          : const [('photo', 'Photo', 'image'), ('position', 'Position', 'move')],
      tools,
    );
    tools.add((id: 'delete', label: 'Delete', icon: 'trash', key: const Key('delete-item'), onTap: c.removeItem));
    final photo = item.photo;
    children.addAll([
      _viewHead(isText ? 'Text box' : 'Photo box', _pageTitle()),
      if (isText) ...[
        _ItemText(key: ValueKey('item-text-${item.id}'), controller: c),
        const SizedBox(height: 8),
      ],
      ...switch (on) {
        'type' => [
            Segmented<TextSize>(
              label: 'Text size',
              options: const [SegOption(TextSize.small, 'Small'), SegOption(TextSize.medium, 'Medium'), SegOption(TextSize.large, 'Large')],
              value: item.size,
              onChanged: (v) => c.updateItem((it) => it.copyWith(size: v)),
            ),
            const SizedBox(height: 8),
            Segmented<BlockAlign>(
              label: 'Alignment',
              options: const [SegOption(BlockAlign.left, 'Left'), SegOption(BlockAlign.center, 'Centre'), SegOption(BlockAlign.right, 'Right')],
              value: item.align,
              onChanged: (v) => c.updateItem((it) => it.copyWith(align: v)),
            ),
          ],
        'font' => [
            _FontPicker(key: const Key('item-font'), value: item.font, onChanged: (v) => c.updateItem((it) => it.copyWith(font: v))),
          ],
        'colour' => [
            Wrap(spacing: 10, runSpacing: 8, children: [
              for (final color in ItemColor.values)
                _Swatch(color: color, selected: item.color == color, onTap: () => c.updateItem((it) => it.copyWith(color: color))),
            ]),
          ],
        'photo' => [
            Align(
              alignment: Alignment.centerLeft,
              child: ZmButton(
                label: photo == null ? 'Choose photo' : 'Replace photo',
                icon: 'imagePlus',
                kind: ZmButtonKind.secondary,
                small: true,
                onPressed: () => onPick(c.selected, item.id),
              ),
            ),
            if (photo != null) ...[
              const SizedBox(height: 8),
              Segmented<PhotoMode>(
                label: 'Photo sizing',
                options: const [SegOption(PhotoMode.fill, 'Fill'), SegOption(PhotoMode.fit, 'Fit')],
                value: photo.mode,
                onChanged: (v) => c.updateItem((it) => it.copyWith(photo: it.photo!.copyWith(mode: v, panX: 0, panY: 0))),
              ),
              LabeledSlider(
                label: 'Zoom',
                value: photo.zoom,
                min: photoLimits.zoomMin,
                max: photoLimits.zoomMax,
                format: (x) => '${x.toStringAsFixed(2)}×',
                onChanged: (x) => c.updateItem((it) => it.copyWith(photo: it.photo!.copyWith(zoom: x)), live: true),
                onChangeEnd: (_) => c.endLive(),
              ),
            ],
          ],
        _ => [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final slot in <ItemSlot?>[null, ...ItemSlot.values])
                ZmChip(label: slot?.label ?? 'Free', selected: item.slot == slot, onLight: true, onPressed: () => c.placeItem(slot)),
            ]),
            const SizedBox(height: 6),
            Segmented<bool>(
              key: const Key('item-bounds'),
              label: 'Keep inside the page',
              small: true,
              options: const [SegOption(false, 'Inside the page'), SegOption(true, 'Can go past the edge')],
              value: item.unbound,
              onChanged: c.setItemUnbound,
            ),
            const SizedBox(height: 8),
            Row(children: [
              const Expanded(child: Text('Rotate', style: zmLabel)),
              ZmIconButton(icon: 'rotR', label: 'Rotate 90°', ink: true, onPressed: () => c.updateItem((it) => it.copyWith(rotation: (it.rotation + 90) % 360))),
            ]),
            const SizedBox(height: 8),
            const Text('Drag it on the page to place it freely, or drag its corner to resize.', style: zmNoteInk),
          ],
      },
    ]);
    return on;
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({required this.tools, required this.current});

  final List<_Tool> tools;
  final String current;

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Zm.surface2, width: 1.5))),
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Row(children: [
          for (final t in tools)
            Expanded(
              child: Semantics(
                button: true,
                selected: t.id == current,
                label: t.id == 'delete' ? 'Delete this item' : t.label,
                excludeSemantics: true,
                onTap: t.onTap,
                child: GestureDetector(
                  key: t.key,
                  behavior: HitTestBehavior.opaque,
                  onTap: t.onTap,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(color: t.id == current ? Zm.surface2 : Colors.transparent, borderRadius: BorderRadius.circular(12)),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      ZmIcon(t.icon, size: 20, color: t.id == current ? Zm.ink : Zm.ink2),
                      const SizedBox(height: 2),
                      Text(t.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 12, color: t.id == current ? Zm.ink : Zm.ink2)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// A row that opens another view, showing what is set there now.
class _NavRow extends StatelessWidget {
  const _NavRow({super.key, required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(children: [
              Expanded(child: Text(label, style: zmLabel)),
              Text(value, style: zmNoteInk),
              const SizedBox(width: 8),
              const ZmIcon('next', size: 16, color: Zm.ink2),
            ]),
          ),
        ),
      );
}

/// Extra text and photo boxes for this page.
class _AddBoxes extends StatelessWidget {
  const _AddBoxes({required this.controller, required this.onPick});

  final EditorController controller;
  final Future<void> Function(int page, [String? itemId]) onPick;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: 8, runSpacing: 8, children: [
        ZmButton(
          key: const Key('add-item-text'),
          label: 'New text box',
          icon: 'plus',
          kind: ZmButtonKind.secondary,
          small: true,
          onPressed: () => c.addItem(ItemKind.text),
        ),
        ZmButton(
          key: const Key('add-item-photo'),
          label: 'New photo box',
          icon: 'imagePlus',
          kind: ZmButtonKind.secondary,
          small: true,
          onPressed: () => onPick(c.selected, c.addItem(ItemKind.photo)),
        ),
      ]),
      if (c.page.items.isNotEmpty) ...[
        const SizedBox(height: 6),
        const Text('Tap an added item on the page to move or change it.', style: zmNoteInk),
      ],
    ]);
  }
}

class _ItemText extends StatefulWidget {
  const _ItemText({super.key, required this.controller});
  final EditorController controller;

  @override
  State<_ItemText> createState() => _ItemTextState();
}

class _ItemTextState extends State<_ItemText> {
  late final _text = TextEditingController(text: widget.controller.item?.text ?? '');

  @override
  void didUpdateWidget(_ItemText old) {
    super.didUpdateWidget(old);
    final stored = widget.controller.item?.text ?? '';
    // Undo and redo change the text under the field.
    if (stored != _text.text) _text.text = stored;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => m.TextField(
        key: const Key('item-text'),
        controller: _text,
        minLines: 2,
        maxLines: 5,
        maxLength: textLimits.full,
        style: zmNoteInk.copyWith(color: Zm.ink),
        decoration: const InputDecoration(hintText: 'Your text…', border: OutlineInputBorder()),
        onChanged: (v) {
          if (!widget.controller.setItemText(v)) {
            toast(context, 'Some characters can’t be printed with the zine’s typewriter font, so they were left out.');
          }
        },
      );
}

/// Full-bleed: this page's photo runs edge to edge with no margin.
class _BleedControls extends StatelessWidget {
  const _BleedControls({required this.controller, required this.isCover});

  final EditorController controller;
  final bool isCover;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final on = c.zine.pageFullBleed(c.selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<bool>(
        label: 'Photo frame',
        options: const [SegOption(false, 'With margins'), SegOption(true, 'Full page')],
        value: on,
        onChanged: c.setPageBleed,
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: LinkButton(
          key: const Key('bleed-all'),
          label: on ? 'Use full page on every page' : 'Use margins on every page',
          onPressed: () => c.setFullBleed(on),
        ),
      ),
      if (on) ...[
        const SizedBox(height: 6),
        const Text(
          'The photo covers this whole page, edge to edge. For a clean print, use borderless printing or a print shop: most home printers leave a thin white edge.',
          style: zmNoteInk,
        ),
        const SizedBox(height: 6),
        Builder(builder: (_) {
          final s = zinePageSize(c.zine);
          final good = pixelsFor(s.widthMm, s.heightMm, printSettings.goodDpi);
          final low = pixelsFor(s.widthMm, s.heightMm, printSettings.lowDpi);
          return Text(
            'Photo size for sharp prints: at least ${good.w} × ${good.h} pixels (${printSettings.goodDpi.round()} DPI on this page). Below ${low.w} × ${low.h} pixels they will look noticeably soft.',
            key: const Key('bleed-resolution'),
            style: zmNoteInk,
          );
        }),
        if (isCover) ...[
          const SizedBox(height: 10),
          const Text('Title over the photo', style: zmLabel),
          const SizedBox(height: 6),
          Segmented<TitleStyle>(
            label: 'Title over the photo',
            options: const [
              SegOption(TitleStyle.outline, 'Outline'),
              SegOption(TitleStyle.white, 'White'),
              SegOption(TitleStyle.none, 'None'),
            ],
            value: c.zine.titleStyleOrDefault,
            onChanged: c.setTitleStyle,
          ),
          const SizedBox(height: 6),
          const Text('Outline is white lettering you see the photo through. White is solid. None hides the title.', style: zmNoteInk),
        ],
      ],
    ]);
  }
}

class _DpiLine extends ConsumerWidget {
  const _DpiLine({required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = controller;
    final photo = c.page.photo;
    if (photo == null) return const SizedBox.shrink();
    final src = ref.read(appServicesProvider).previews.sizeOf(photo.imageId);
    final s = zinePageSize(c.zine);
    final slot = pageBoxes(c.role, s.widthMm, s.heightMm, fullBleed: c.zine.pageFullBleed(c.selected)).photo;
    if (src == null || slot == null) return const SizedBox.shrink();
    final dpi = resolvePhoto(slot, photo, src.w, src.h).dpi;
    final d = dpi.round();
    final text = switch (dpiStatus(dpi)) {
      DpiStatus.ok => 'Print quality: good (about $d DPI at this size).',
      DpiStatus.warn => 'About $d DPI at this size: may print a little soft. Zoom out or use a larger photo.',
      DpiStatus.low => 'About $d DPI at this size: too low for a sharp print. Use a larger photo or zoom out.',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(text,
          style: TextStyle(
            fontFamily: Zm.font,
            fontWeight: FontWeight.w700,
            fontSize: 13,
            color: dpiStatus(dpi) == DpiStatus.low ? Zm.danger : Zm.ink2,
          )),
    );
  }
}

class _TextControls extends StatelessWidget {
  const _TextControls({required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final mode = c.page.textMode;
    final range = fullTextRangePt(zinePageSize(c.zine).widthMm, c.page.textSize);
    final t = pageTextLayout(c.zine, c.selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<TextMode>(
        label: 'Text style',
        options: const [
          SegOption(TextMode.caption, 'Caption', icon: 'caption'),
          SegOption(TextMode.full, 'Full page', icon: 'text'),
          SegOption(TextMode.blank, 'Blank', icon: 'blank'),
        ],
        value: mode,
        onChanged: c.setTextMode,
      ),
      const SizedBox(height: 10),
      if (mode == TextMode.caption)
        _GuardedText(controller: c, field: TextField.caption, label: 'Caption', hint: 'A short line at the bottom of the page', lines: 3)
      else if (mode == TextMode.full) ...[
        _GuardedText(controller: c, field: TextField.body, label: 'Page text', hint: 'Write as much as the page holds', lines: 7),
        const SizedBox(height: 6),
        Text(
          t != null
              ? 'Set at ${(t.sizeMm * ptPerMm).toStringAsFixed(1)} pt. Text shrinks to fit, down to ${range.min.toStringAsFixed(1)} pt.'
              : 'Text starts at ${range.max.toStringAsFixed(1)} pt and shrinks to fit, down to ${range.min.toStringAsFixed(1)} pt.',
          style: zmNoteInk,
        ),
      ] else
        const Text('This page prints empty. Good for breathing room.', style: zmNoteInk),
    ]);
  }
}

class _BackControls extends StatelessWidget {
  const _BackControls({required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<BackMode>(
        label: 'Back cover',
        options: const [SegOption(BackMode.blank, 'Blank', icon: 'blank'), SegOption(BackMode.text, 'Short line', icon: 'text')],
        value: c.page.backMode,
        onChanged: c.setBackMode,
      ),
      if (c.page.backMode == BackMode.text) ...[
        const SizedBox(height: 10),
        _GuardedText(controller: c, field: TextField.backText, label: 'Back cover line', hint: 'A date, a credit, a thank-you'),
      ],
    ]);
  }
}

/// A text field whose edits are refused once the page is full, and which
/// follows undo/redo.
class _GuardedText extends StatefulWidget {
  const _GuardedText({super.key, required this.controller, required this.field, required this.label, required this.hint, this.lines = 1, this.styled = false});

  /// Adds bold/italic/underline, alignment and font below the field. The view's
  /// heading already names the field then.
  final bool styled;

  final EditorController controller;
  final TextField field;
  final String label;
  final String hint;
  final int lines;

  @override
  State<_GuardedText> createState() => _GuardedTextState();
}

class _GuardedTextState extends State<_GuardedText> {
  late final TextEditingController _text = TextEditingController(text: widget.controller.textOf(widget.field));
  String? _note;
  Timer? _noteTimer;

  int get _limit => switch (widget.field) {
        TextField.title => textLimits.title,
        TextField.caption => textLimits.caption,
        TextField.body => textLimits.full,
        TextField.backText => textLimits.back,
      };

  @override
  void didUpdateWidget(_GuardedText old) {
    super.didUpdateWidget(old);
    final model = widget.controller.textOf(widget.field);
    if (_text.text != model && !_text.value.composing.isValid) {
      // Undo/redo (or a refused edit) changed the text under us.
      _text.value = TextEditingValue(text: model, selection: TextSelection.collapsed(offset: model.length));
    }
  }

  void _say(String note) {
    setState(() => _note = note);
    _noteTimer?.cancel();
    _noteTimer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _note = null);
    });
  }

  void _changed(String v) {
    final r = widget.controller.setText(widget.field, v);
    final model = widget.controller.textOf(widget.field);
    if (r == TextEditResult.full) _say('That’s all that fits on this page.');
    if (r == TextEditResult.charsRemoved) _say('Some characters can’t be printed with the zine’s font, so they were left out.');
    if (_text.text != model) {
      final caret = (_text.selection.baseOffset - (v.length - model.length)).clamp(0, model.length);
      _text.value = TextEditingValue(text: model, selection: TextSelection.collapsed(offset: caret));
    }
    setState(() {});
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = _text.text.runes.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (!widget.styled) ...[
        Text(widget.label, style: zmLabel),
        const SizedBox(height: 6),
      ],
      m.TextField(
        key: Key('field-${widget.field.name}'),
        controller: _text,
        minLines: widget.lines,
        maxLines: widget.lines == 1 ? 1 : widget.lines + 3,
        maxLength: _limit,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        onChanged: _changed,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(
          fontFamily: widget.lines > 1 ? Zm.printFont : Zm.font,
          fontWeight: widget.lines > 1 ? FontWeight.w400 : FontWeight.w600,
          fontSize: 16,
          height: widget.lines > 1 ? 1.45 : null,
          color: Zm.ink,
        ),
        decoration: zmFieldDecoration(hint: widget.hint),
      ),
      const SizedBox(height: 4),
      Row(children: [
        Expanded(
          child: _note == null
              ? const SizedBox.shrink()
              : Text(_note!, style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 13, color: Zm.danger)),
        ),
        Text('$n / $_limit',
            style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 13, color: n >= _limit * 0.9 ? Zm.near : Zm.ink2)),
      ]),
      if (widget.styled) ValueListenableBuilder<TextEditingValue>(
        valueListenable: _text,
        builder: (context, v, _) => _StyleBar(
          controller: widget.controller,
          field: widget.field,
          selection: v.selection,
          onRefused: () => _say('That’s all that fits on this page.'),
        ),
      ),
    ]);
  }
}

/// Bold / italic / underline for the selection, block alignment and font.
class _StyleBar extends ConsumerWidget {
  const _StyleBar({required this.controller, required this.field, required this.selection, required this.onRefused});

  final EditorController controller;
  final TextField field;
  final TextSelection selection;
  final VoidCallback onRefused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = controller;
    final len = c.textOf(field).length;
    final a = selection.isValid ? selection.start.clamp(0, len) : len;
    final b = selection.isValid ? selection.end.clamp(0, len) : len;
    final usual = field == TextField.backText ? BlockAlign.center : BlockAlign.left;
    final style = c.page.textStyle;
    final font = style?.font ?? defaultFont;
    Widget markBtn(MarkFlag flag, String label, TextStyle look) {
      // Cover titles start bold, so a bold mark there means "not bold".
      final marked = c.hasTextMark(field, a, b, flag);
      final on = flag == MarkFlag.bold && field == TextField.title ? !marked : marked;
      return Semantics(
        button: true,
        toggled: on,
        label: flag.name,
        child: ZmChip(
          key: Key('style-${field.name}-${flag.name}'),
          label: label,
          selected: on,
          onLight: true,
          onPressed: () {
            if (!c.toggleTextMark(field, a, b, flag)) onRefused();
          },
        ),
      );
    }

    Widget title(String t) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 4),
          child: Text(t, style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 12, color: Zm.ink2)),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      title('Style'),
      Wrap(spacing: 6, runSpacing: 6, children: [
        markBtn(MarkFlag.bold, 'B', const TextStyle(fontWeight: FontWeight.w800)),
        markBtn(MarkFlag.italic, 'I', const TextStyle(fontStyle: FontStyle.italic)),
        markBtn(MarkFlag.underline, 'U', const TextStyle(decoration: TextDecoration.underline)),
      ]),
      title('Alignment'),
      Segmented<BlockAlign>(
        key: Key('align-${field.name}'),
        label: 'Alignment',
        small: true,
        options: const [
          SegOption(BlockAlign.left, 'Left'),
          SegOption(BlockAlign.center, 'Centre'),
          SegOption(BlockAlign.right, 'Right'),
          SegOption(BlockAlign.justify, 'Justify'),
        ],
        value: style?.align ?? usual,
        onChanged: (v) {
          if (!c.setTextAlign(v, usual)) onRefused();
        },
      ),
      title('Font'),
      _FontPicker(
        key: Key('font-${field.name}'),
        value: font,
        onChanged: (v) {
          if (!c.setTextFont(v)) onRefused();
        },
      ),
    ]);
  }
}

/// The print-font dropdown; locked fonts open the upgrade sheet.
class _FontPicker extends ConsumerWidget {
  const _FontPicker({super.key, required this.value, required this.onChanged});

  final FontId value;
  final ValueChanged<FontId> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider).value;
    bool fontAllowed(FontId f) => (lib?.isAllowed(f.feature) ?? false) || f == value;
    // Themed like the other controls (surface fill, app font and ink);
    // ellipsised so long names fit a narrow landscape panel.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: Zm.surface2, borderRadius: BorderRadius.circular(14)),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<FontId>(
          value: value,
          isExpanded: true,
          dropdownColor: Zm.surface,
          borderRadius: BorderRadius.circular(14),
          iconEnabledColor: Zm.ink2,
          style: const TextStyle(fontFamily: Zm.font, fontSize: 15, color: Zm.ink),
          items: [
            for (final f in FontId.values)
              DropdownMenuItem(
                value: f,
                child: Text(fontAllowed(f) ? f.label : '${f.label} (Pro)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: f.family,
                        fontSize: 15,
                        color: fontAllowed(f) ? Zm.ink : Zm.ink2,
                        fontWeight: f == FontId.display ? FontWeight.w700 : FontWeight.w400)),
              ),
          ],
          onChanged: (v) {
            if (v == null || v == value) return;
            if (!allowOrUpgrade(context, ref, v.feature)) return;
            onChanged(v);
          },
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.selected, required this.onTap});

  final ItemColor color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: selected,
        label: color.label,
        excludeSemantics: true,
        child: GestureDetector(
          key: Key('item-color-${color.name}'),
          onTap: onTap,
          child: Container(
            width: 36,
            height: 36,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? Zm.ink : Colors.transparent, width: 2)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF000000 | int.parse(color.hex.substring(1), radix: 16)),
                border: Border.all(color: const Color(0x401D1C22), width: 1),
              ),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------- strip

class _Strip extends ConsumerStatefulWidget {
  const _Strip({required this.controller, required this.vertical});

  final EditorController controller;
  final bool vertical;

  @override
  ConsumerState<_Strip> createState() => _StripState();
}

class _StripState extends ConsumerState<_Strip> {
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};
  int _shown = -1;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final previews = ref.read(appServicesProvider).previews;
    final spreads = c.spreads;
    if (_shown != c.spreadIndex) {
      _shown = c.spreadIndex;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _keys[_shown]?.currentContext;
        if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 200), alignment: 0.5);
      });
    }
    final s = zinePageSize(c.zine);
    const thumbH = 54.0;
    final tw = (thumbH * s.widthMm / s.heightMm).roundToDouble();
    return ListView.separated(
      controller: _scroll,
      scrollDirection: widget.vertical ? Axis.vertical : Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: spreads.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8, height: 8),
      itemBuilder: (context, i) {
        final sp = spreads[i];
        final label = sp.length == 1 ? (sp.first == 1 ? 'Cover' : 'Back') : '${sp[0]}–${sp[1]}';
        final current = i == c.spreadIndex;
        return Semantics(
          key: _keys.putIfAbsent(i, GlobalKey.new),
          button: true,
          selected: current,
          label: sp.length == 1 ? (sp.first == 1 ? 'Front cover' : 'Back cover') : 'Pages $label',
          excludeSemantics: true,
          child: GestureDetector(
            onTap: () => c.goSpread(i),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              decoration: BoxDecoration(
                color: current ? const Color(0xFFF6F5FA) : Zm.glass,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final p in sp)
                    SizedBox(
                      width: tw,
                      height: thumbH,
                      child: RepaintBoundary(
                        child: CustomPaint(painter: PagePainter(zine: c.zine, page: p, previews: previews, target: RenderTarget.thumb)),
                      ),
                    ),
                ]),
                const SizedBox(height: 2),
                Text(label,
                    style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 12, color: current ? Zm.ink : Zm.onBg2)),
              ]),
            ),
          ),
        );
      },
    );
  }
}
