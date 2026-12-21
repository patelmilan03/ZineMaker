// The editor's view model: the zine being edited, the selected page, undo/redo
// (B5, D16b) and autosave. Ported from the demo's ui/editor.js state logic;
// widgets only call these methods and repaint.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/zine_repository.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/items.dart';
import '../../../domain/core/layout.dart';
import '../../../domain/core/model.dart';
import '../../../domain/core/model.dart' as core show swapLayout, swapSpread, changeFormat, setPageKind;
import '../../../domain/editing/history.dart';
import '../../../domain/editing/text_rules.dart';
import '../../../domain/core/rich_text.dart';
import '../../../platform/render/render.dart' show pageTextLayout;

enum TextField { title, caption, body, backText }

enum TextEditResult { accepted, full, charsRemoved }

enum SaveStatus { saved, saving, error }

/// What the panel is about (#122). A selected box takes over from the view.
enum PanelView { page, photo, text, background, zine }

typedef ImageSizeOf = ({double w, double h})? Function(String imageId);

class EditorController extends ChangeNotifier {
  EditorController({
    required Zine zine,
    required this.repo,
    required this.imageSize,
    Clock? clock,
    int initialPage = 1,
    this.onSaved,
  })  : _history = EditHistory<Zine>(zine, clock: clock),
        _selected = initialPage.clamp(1, zine.pageCount),
        _clock = clock ?? DateTime.now {
    _photosSeen.addAll(imageIdsOf(zine));
  }

  final ZineRepository repo;
  final ImageSizeOf imageSize;
  final void Function(Zine zine)? onSaved;
  final Clock _clock;
  final EditHistory<Zine> _history;
  final Set<String> _photosSeen = {};

  int _selected;
  SaveStatus _status = SaveStatus.saved;
  Timer? _saveTimer;
  bool _dirty = false;
  bool _closed = false;
  String? _savedJson;

  Zine get zine => _history.value;
  int get selected => _selected;
  SaveStatus get status => _status;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;
  List<List<int>> get spreads => spreadsOf(zine);
  int get spreadIndex => spreads.indexWhere((s) => s.contains(_selected));
  Page get page => zine.pages[_selected - 1];
  PageRole get role => pageRole(zine, _selected);

  bool photoCapable(int p) {
    final r = pageRole(zine, p);
    return r == PageRole.cover || r == PageRole.photo;
  }

  // ------------------------------------------------------------ selection

  PanelView _view = PanelView.page;
  String _tool = '';

  /// The panel's view, falling back to the page view when the page no longer
  /// has what the view was about.
  PanelView get view => switch (_view) {
        PanelView.photo when !photoCapable(_selected) => PanelView.page,
        PanelView.text when wordsField(_selected) == null => PanelView.page,
        _ => _view,
      };

  /// The open tool in the view's bottom row ('' is the first one).
  String get tool => _tool;

  /// The words page [p] holds, if any.
  TextField? wordsField(int p) {
    final pg = zine.pages[p - 1];
    return switch (pageRole(zine, p)) {
      PageRole.cover => TextField.title,
      PageRole.text => switch (pg.textMode) { TextMode.caption => TextField.caption, TextMode.full => TextField.body, _ => null },
      PageRole.back => pg.backMode == BackMode.text ? TextField.backText : null,
      _ => null,
    };
  }

  void setView(PanelView view, {String tool = ''}) {
    if (view == _view && tool == _tool && _itemId == null) return;
    _view = view;
    _tool = tool;
    _itemId = null;
    _history.breakCoalescing();
    notifyListeners();
  }

  void setTool(String tool) {
    if (tool == _tool) return;
    _tool = tool;
    notifyListeners();
  }

  /// The tour starts each editor step from the page view.
  void showPage(int p) {
    select(p);
    setView(PanelView.page);
  }

  void _toPageView() {
    _view = PanelView.page;
    _tool = '';
  }

  void select(int p) {
    if (p == _selected) return;
    _itemId = null;
    _toPageView();
    _selected = p.clamp(1, zine.pageCount);
    _history.breakCoalescing();
    notifyListeners();
  }

  void goSpread(int i) {
    final pages = spreads[i.clamp(0, spreads.length - 1)];
    select(pages.firstWhere(photoCapable, orElse: () => pages.first));
  }

  // ------------------------------------------------------------ edits

  Zine _withPage(Zine z, int p, Page page) {
    final pages = List<Page>.of(z.pages);
    pages[p - 1] = page;
    return z.copyWith(pages: pages);
  }

  void _commit(Zine next, {String? coalesceKey}) {
    _history.commit(next.copyWith(updatedAt: _clock().millisecondsSinceEpoch), coalesceKey: coalesceKey);
    _changed();
  }

  void _changed() {
    for (final id in imageIdsOf(zine)) {
      _photosSeen.add(id);
    }
    _dirty = true;
    _status = SaveStatus.saving;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: autosaveMs), flush);
    notifyListeners();
  }

  int _limit(TextField f) => switch (f) {
        TextField.title => textLimits.title,
        TextField.caption => textLimits.caption,
        TextField.body => textLimits.full,
        TextField.backText => textLimits.back,
      };

  String textOf(TextField f) => switch (f) {
        TextField.title => page.title,
        TextField.caption => page.caption,
        TextField.body => page.body,
        TextField.backText => page.backText,
      };

  /// Sets text on the selected page. Refuses text that would not fit and
  /// drops characters the print font lacks (D13f).
  TextEditResult setText(TextField field, String value) {
    final filtered = filterPrintable(value);
    var text = filtered.text;
    if (text.runes.length > _limit(field)) text = String.fromCharCodes(text.runes.take(_limit(field)));
    final old = page;
    final style = withMarks(old.textStyle, partOf(field), rebaseMarks(textOf(field), text, old.textStyle?.marksFor(partOf(field))));
    final restyled = style == null ? old.copyWith(clearTextStyle: true) : old.copyWith(textStyle: style);
    final next = switch (field) {
      TextField.title => restyled.copyWith(title: text),
      TextField.caption => restyled.copyWith(caption: text),
      TextField.body => restyled.copyWith(body: text),
      TextField.backText => restyled.copyWith(backText: text),
    };
    var z = _withPage(zine, _selected, next);
    final t = pageTextLayout(z, _selected);
    if (t != null && !t.fits) return TextEditResult.full;
    if (field == TextField.title && zine.nameLinked) {
      final name = text.trim();
      z = z.copyWith(name: name.isEmpty ? 'Untitled zine' : name);
    }
    if (text != textOf(field)) _commit(z, coalesceKey: 'p$_selected.${field.name}');
    return filtered.removed ? TextEditResult.charsRemoved : TextEditResult.accepted;
  }

  static TextPart partOf(TextField field) => switch (field) {
        TextField.title => TextPart.title,
        TextField.caption => TextPart.caption,
        TextField.body => TextPart.body,
        TextField.backText => TextPart.backText,
      };

  /// Applies a text block style if the text still fits; false when it doesn't.
  bool _setStyle(TextBlockStyle? style) {
    final clean = cleanTextStyle(style);
    final next = clean == null ? page.copyWith(clearTextStyle: true) : page.copyWith(textStyle: clean);
    final z = _withPage(zine, _selected, next);
    final t = pageTextLayout(z, _selected);
    if (t != null && !t.fits) return false;
    _commit(z);
    return true;
  }

  /// Bold / italic / underline on for the selection (or the caret's word), or off.
  bool toggleTextMark(TextField field, int start, int end, MarkFlag flag) {
    final part = partOf(field);
    final marks = toggleMark(textOf(field), page.textStyle?.marksFor(part), start, end, flag);
    return _setStyle(withMarks(page.textStyle, part, marks));
  }

  bool hasTextMark(TextField field, int start, int end, MarkFlag flag) =>
      hasMark(textOf(field), page.textStyle?.marksFor(partOf(field)), start, end, flag);

  /// Alignment for the page's text block; [usual] (the block's default) is stored as nothing.
  bool setTextAlign(BlockAlign align, BlockAlign usual) {
    final s = page.textStyle;
    return _setStyle(TextBlockStyle(align: align == usual ? null : align, font: s?.font, marks: s?.marks ?? const {}));
  }

  bool setTextFont(FontId font) {
    final s = page.textStyle;
    return _setStyle(TextBlockStyle(align: s?.align, font: font, marks: s?.marks ?? const {}));
  }

  void setTextMode(TextMode mode) {
    if (page.textMode == mode) return;
    _commit(_withPage(zine, _selected, page.copyWith(textMode: mode)));
  }

  /// Make the selected page a photo page or a text page (back cover: photo or back).
  void setPageKind(PageRole kind) {
    if (role == kind) return;
    _itemId = null;
    _commit(core.setPageKind(zine, _selected, kind));
  }

  void setTextSize(TextSize size) {
    if (page.textSize == size) return;
    _commit(_withPage(zine, _selected, page.copyWith(textSize: size)));
  }

  void setBackMode(BackMode mode) {
    if (page.backMode == mode) return;
    _commit(_withPage(zine, _selected, page.copyWith(backMode: mode)));
  }

  void rename(String name) {
    final v = filterPrintable(name).text.trim();
    if (v.isEmpty || (v == zine.name && !zine.nameLinked)) return;
    final cut = String.fromCharCodes(v.runes.take(textLimits.name));
    _commit(zine.copyWith(name: cut, nameLinked: false));
  }

  // ------------------------------------------------------------ photos

  /// Puts photo [imageId] on page [p], keeping the Fill/Fit choice.
  void setPhoto(int p, String imageId) {
    final old = zine.pages[p - 1];
    final photo = newPhoto(imageId).copyWith(mode: old.photo?.mode);
    _selected = p;
    _history.breakCoalescing();
    _commit(_withPage(zine, p, old.copyWith(photo: photo)));
  }

  /// Removes the photo. Its file stays until the editor closes (undo).
  void removePhoto() {
    if (page.photo == null) return;
    _commit(_withPage(zine, _selected, page.copyWith(clearPhoto: true)));
  }

  Photo _clamped(int p, Photo photo) {
    final src = imageSize(photo.imageId);
    if (src == null) return photo;
    final size = zinePageSize(zine);
    final slot = pageBoxes(pageRole(zine, p), size.widthMm, size.heightMm, fullBleed: zine.pageFullBleed(p)).photo;
    if (slot == null) return photo;
    final r = resolvePhoto(slot, photo, src.w, src.h);
    return photo.copyWith(panX: r.panX, panY: r.panY);
  }

  /// The photo's position on a 0 to 100 scale per axis (50 is centred), or
  /// null when there is no photo to place. An axis with no room to move reads 50.
  ({double x, double y})? photoPosition() {
    final photo = page.photo;
    final src = photo == null ? null : imageSize(photo.imageId);
    if (photo == null || src == null) return null;
    final size = zinePageSize(zine);
    final slot = pageBoxes(pageRole(zine, _selected), size.widthMm, size.heightMm, fullBleed: zine.pageFullBleed(_selected)).photo;
    if (slot == null) return null;
    final lim = panLimitFractions(slot, photo, src.w, src.h);
    double scale(double pan, double l) => l > 1e-6 ? (50 + (pan / l) * 50).clamp(0.0, 100.0) : 50.0;
    return (x: scale(photo.panX, lim.x), y: scale(photo.panY, lim.y));
  }

  /// Moves the photo to [x] and/or [y] on the 0 to 100 scale (live, like the other sliders).
  void setPhotoPosition({double? x, double? y}) {
    final photo = page.photo;
    final src = photo == null ? null : imageSize(photo.imageId);
    if (photo == null || src == null) return;
    final size = zinePageSize(zine);
    final slot = pageBoxes(pageRole(zine, _selected), size.widthMm, size.heightMm, fullBleed: zine.pageFullBleed(_selected)).photo;
    if (slot == null) return;
    final lim = panLimitFractions(slot, photo, src.w, src.h);
    livePhoto((p) => p.copyWith(
          panX: x == null ? null : ((x - 50) / 50) * lim.x,
          panY: y == null ? null : ((y - 50) / 50) * lim.y,
        ));
  }

  void _photoEdit(Photo Function(Photo) f, {bool live = false, int? pageNumber}) {
    final p = pageNumber ?? _selected;
    final pg = zine.pages[p - 1];
    final photo = pg.photo;
    if (photo == null) return;
    final next = _withPage(zine, p, pg.copyWith(photo: _clamped(p, f(photo))));
    if (live) {
      _history.replace(next);
      notifyListeners();
    } else {
      _commit(next);
    }
  }

  /// Changes during a drag, pinch or slider move: shown at once, one undo
  /// step when [endLive] runs on release.
  void livePhoto(Photo Function(Photo) f, {int? page}) {
    if (page != null && page != _selected) select(page);
    _photoEdit(f, live: true);
  }

  void endLive() {
    final live = _history.value;
    _history.commit(live.copyWith(updatedAt: _clock().millisecondsSinceEpoch));
    _changed();
  }

  void setPhotoMode(PhotoMode mode) {
    if (page.photo == null || page.photo!.mode == mode) return;
    _photoEdit((p) => p.copyWith(mode: mode, panX: 0, panY: 0));
  }

  void quarterTurn(int dir) => _photoEdit((p) => p.copyWith(quarter: ((p.quarter + dir) % 4 + 4) % 4));

  void resetPhoto() => _photoEdit((p) => p.copyWith(zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0));

  double clampZoom(double z) => math.min(photoLimits.zoomMax, math.max(photoLimits.zoomMin, z));

  // ------------------------------------------------------------ added items

  String? _itemId;

  /// The added text or photo being edited, on the selected page.
  PageItem? get item => page.items.where((it) => it.id == _itemId).firstOrNull;

  void selectItem(int p, String? id) {
    if (p == _selected && id == _itemId) return;
    select(p);
    if (id != _itemId) _tool = '';
    if (id == null) _view = PanelView.page;
    _itemId = id;
    _history.breakCoalescing();
    notifyListeners();
  }

  String addItem(ItemKind kind) {
    final f = freeFrac(kind);
    final added = PageItem(id: uid('x'), kind: kind, x: f.x, y: f.y, w: f.w, h: f.h);
    _itemId = added.id;
    _tool = '';
    _history.breakCoalescing();
    _commit(_withPage(zine, _selected, page.copyWith(items: [...page.items, added])));
    return added.id;
  }

  void removeItem() {
    final id = _itemId;
    if (id == null) return;
    _itemId = null;
    _toPageView();
    _commit(_withPage(zine, _selected, page.copyWith(items: [for (final it in page.items) if (it.id != id) it])));
  }

  PageItem _clampedItem(PageItem it) {
    final photo = it.photo;
    final src = photo == null ? null : imageSize(photo.imageId);
    if (photo == null || src == null) return it;
    final size = zinePageSize(zine);
    final r = resolvePhoto(contentBox(it, size.widthMm, size.heightMm), photo, src.w, src.h);
    return it.copyWith(photo: photo.copyWith(panX: r.panX, panY: r.panY));
  }

  /// Changes item [id] on page [p] (default: the selected item). [live] is a
  /// drag or slider move; [endLive] makes it one undo step.
  void updateItem(PageItem Function(PageItem) f, {String? id, int? p, bool live = false, String? coalesceKey}) {
    final number = p ?? _selected;
    final target = id ?? _itemId;
    final pg = zine.pages[number - 1];
    if (!pg.items.any((it) => it.id == target)) return;
    final next = _withPage(zine, number, pg.copyWith(items: [for (final it in pg.items) it.id == target ? _clampedItem(f(it)) : it]));
    if (live) {
      _history.replace(next);
      notifyListeners();
    } else {
      _commit(next, coalesceKey: coalesceKey);
    }
  }

  /// False when characters the print font lacks had to be dropped.
  bool setItemText(String value) {
    final filtered = filterPrintable(value);
    final text = String.fromCharCodes(filtered.text.runes.take(textLimits.full));
    updateItem((it) => it.copyWith(text: text), coalesceKey: 'item.$_itemId');
    return !filtered.removed;
  }

  void placeItem(ItemSlot? slot) {
    final size = zinePageSize(zine);
    updateItem((it) => slot == null
        ? it.copyWith(clearSlot: true)
        : it.copyWith(slot: slot, frac: slotFrac(slot, size.widthMm, size.heightMm)));
  }

  void setItemPhoto(int p, String id, String imageId) =>
      updateItem((it) => it.copyWith(photo: newPhoto(imageId).copyWith(mode: it.photo?.mode)), id: id, p: p);

  // ------------------------------------------------------------ backgrounds

  void setPageBackground(PageBackground bg) {
    if (page.background == bg) return;
    _commit(_withPage(zine, _selected, page.copyWith(background: bg)));
  }

  void setZineBackground(BackgroundSettings bg) =>
      _commit(zine.copyWith(background: BackgroundOverrides.of(bg)), coalesceKey: 'zine.background');

  void resetPageBackgrounds() =>
      _commit(zine.copyWith(pages: [for (final p in zine.pages) p.copyWith(background: PageBackground.inherit)]));

  /// Swap sides (all spreads, or just the selected one). The selection follows
  /// the content to its new page, so only the preview changes (#41).
  void swapLayout({bool spreadOnly = false}) {
    final next = spreadOnly ? core.swapSpread(zine, _selected) : core.swapLayout(zine);
    _selected = partnerPage(zine, _selected);
    _commit(next);
  }

  /// Edge to edge or margins for the selected page only.
  void setPageBleed(bool on) {
    if (zine.pageFullBleed(_selected) == on) return;
    _commit(zine.withPageBleed(_selected, on));
  }

  /// The same frame on every page, dropping each page's own choice.
  void setFullBleed(bool on) => _commit(zine.withFullBleed(on));

  /// Keep the selected item inside the page, or let it run past the edge.
  void setItemUnbound(bool unbound) => updateItem((it) => unbound
      ? it.copyWith(unbound: true)
      : it.copyWith(unbound: false, frac: fitInside(it.frac), clearSlot: true));

  void setTitleStyle(TitleStyle style) {
    if (zine.titleStyleOrDefault == style) return;
    _commit(zine.copyWith(titleStyle: style));
  }

  /// Switch format or page count (see core changeFormat). Undoable; the
  /// selection follows (the back cover stays selected if it was).
  FormatChange changeFormat(ZineFormat format, int pageCount) {
    final oldCount = zine.pageCount;
    final r = core.changeFormat(zine, format, pageCount);
    _selected = _mapPage(_selected, oldCount, r.zine.pageCount);
    _history.breakCoalescing();
    _commit(r.zine);
    return r;
  }

  static int _mapPage(int p, int oldCount, int newCount) {
    if (p == oldCount) return newCount; // back cover
    return p.clamp(1, newCount - 1);
  }

  // ------------------------------------------------------------ undo/redo

  void undo() => _travel(_history.undo);

  void redo() => _travel(_history.redo);

  void _travel(Zine Function() move) {
    final before = zine;
    move();
    final after = zine;
    if (identical(before, after)) return;
    if (before.pageCount != after.pageCount) {
      _selected = _mapPage(_selected, before.pageCount, after.pageCount);
      _changed();
      return;
    }
    final changed = _firstChangedPage(before, after);
    if (changed != null && !spreads[spreadIndex].contains(changed)) _selected = changed;
    if (changed != null && pageRole(after, _selected) != pageRole(before, _selected)) _selected = changed;
    _changed();
  }

  int? _firstChangedPage(Zine a, Zine b) {
    if (a.layout != b.layout) return null;
    for (var i = 0; i < a.pages.length; i++) {
      if (jsonEncode(a.pages[i].toJson()) != jsonEncode(b.pages[i].toJson())) return i + 1;
    }
    return null;
  }

  // ------------------------------------------------------------ saving

  Future<void> flush() async {
    _saveTimer?.cancel();
    if (!_dirty) return;
    _dirty = false;
    final z = zine;
    final json = jsonEncode(z.toJson());
    if (json == _savedJson) {
      _setStatus(SaveStatus.saved);
      return;
    }
    try {
      await repo.put(z);
      _savedJson = json;
      onSaved?.call(z);
      _setStatus(SaveStatus.saved);
    } catch (e) {
      debugPrint('[editor] save failed: $e');
      _dirty = true;
      _setStatus(SaveStatus.error);
    }
  }

  void _setStatus(SaveStatus s) {
    _status = s;
    if (!_closed) notifyListeners();
  }

  /// Saves, then deletes photo files no page uses any more (undo is gone).
  Future<void> close() async {
    await flush();
    _closed = true;
    final used = imageIdsOf(zine).toSet();
    for (final id in _photosSeen) {
      if (!used.contains(id)) await repo.images.deleteImage(id);
    }
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }
}
