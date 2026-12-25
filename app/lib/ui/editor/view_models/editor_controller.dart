// The editor's view model: the zine being edited, the selected page, undo/redo
// (B5, D16b) and autosave. Ported from the demo's ui/editor.js state logic;
// widgets only call these methods and repaint.

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/zine_repository.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/decor.dart';
import '../../../domain/core/items.dart';
import '../../../domain/core/layout.dart';
import '../../../domain/core/looks.dart';
import '../../../domain/core/model.dart';
import '../../../domain/core/model.dart' as core show swapLayout, swapSpread, changeFormat, setPageKind, setPageStyle;
import '../../../domain/editing/history.dart';
import '../../../domain/editing/page_order.dart';
import '../../../domain/editing/text_rules.dart';
import '../../../domain/core/rich_text.dart';
import '../../../domain/core/title_ink.dart';
import '../../../platform/render/render.dart' show pageTextLayout;
import 'edit_memory.dart';

enum TextField { title, caption, body, backText }

enum TextEditResult { accepted, full, charsRemoved }

enum SaveStatus { saved, saving, error }

/// The drawer's four tabs. Each shows its tools as tiles; a tool that needs
/// settings opens its own tray in their place.
enum EditorTab {
  photo('Photo'),
  text('Text'),
  page('Page'),
  zine('Zine');

  const EditorTab(this.label);
  final String label;
}

enum Tray {
  // photo
  crop('Crop'),
  fit('Fill or fit'),
  straighten('Straighten'),
  look('Look'),
  // text
  write('Write'),
  font('Font'),
  size('Size'),
  align('Align'),
  colour('Colour'),
  titleStyle('Title style'),
  // an added box
  place('Place'),
  // page and zine
  layout('Layout'),
  background('Background'),
  stickers('Stickers'),
  draw('Draw'),
  paper('Paper size'),
  oneLook('One look for every photo'),
  // a selected sticker
  stickerColour('Colour'),
  stickerTurn('Turn and size');

  const Tray(this.label);
  final String label;
}

/// What a finger does while the Draw tray is open; [tool] null rubs lines out.
class DrawingPen {
  const DrawingPen({this.tool = StrokeTool.pen, this.color = '#b3134f', this.width = 0.016});

  final StrokeTool? tool;
  final String color;
  final double width; // fraction of the page width

  static const minWidth = 0.004, maxWidth = 0.05;
}

typedef ImageSizeOf = ({double w, double h})? Function(String imageId);

/// The pixels of the cover photo behind the title; null when there is no photo.
typedef PixelsUnderTitle = Future<List<int>?> Function(Zine zine);

class EditorController extends ChangeNotifier {
  EditorController({
    required Zine zine,
    required this.repo,
    required this.imageSize,
    Clock? clock,
    int initialPage = 1,
    EditorTab? initialTab,
    this.pixelsUnderTitle,
    this.onSaved,
    this.memory,
  })  : _history = EditHistory<Zine>(zine, clock: clock),
        _selected = initialPage.clamp(1, zine.pageCount),
        _tab = initialTab ?? EditorTab.photo,
        _clock = clock ?? DateTime.now {
    final kept = memory?.take(zine);
    if (kept != null) {
      _history = kept.history..breakCoalescing();
      _photosSeen.addAll(kept.photos);
    }
    _photosSeen.addAll(imageIdsOf(zine));
    _inkSeen = _inkSource;
  }

  /// Where undo waits between visits; null forgets it on close.
  final EditMemory? memory;

  final ZineRepository repo;
  final ImageSizeOf imageSize;
  final PixelsUnderTitle? pixelsUnderTitle;
  final void Function(Zine zine)? onSaved;
  final Clock _clock;
  EditHistory<Zine> _history;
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

  EditorTab _tab;
  Tray? _tray;

  EditorTab get tab => _tab;

  // The page's own photo was tapped, so one finger moves it.
  bool _photoPicked = false;

  /// One finger moves the photo of page [p] only after a tap on it, or while
  /// Crop is open. Otherwise a swipe turns the page.
  bool photoMoves(int p) => editing(p) && item == null && sticker == null && photo != null && (_photoPicked || tray == Tray.crop);

  /// Page [p] is being edited: the selected page, or the other half of a photo
  /// that runs across it.
  bool editing(int p) => p == _selected || (isSpanSpread(zine, p) && p == partnerPage(zine, _selected));

  /// The photo of the selected page was tapped.
  void pickPhoto() {
    _photoPicked = true;
    notifyListeners();
  }

  /// The open tray, or null while the tab shows its tiles. A tray closes by
  /// itself when what it was about is gone, for example after an undo.
  Tray? get tray => switch (_tray) {
        Tray.crop || Tray.fit || Tray.straighten || Tray.look when photo == null => null,
        Tray.stickerColour || Tray.stickerTurn when sticker == null => null,
        Tray.write || Tray.font || Tray.align when item?.kind != ItemKind.text && wordsField(_selected) == null => null,
        Tray.size when item?.kind != ItemKind.text && wordsField(_selected) != TextField.body => null,
        Tray.colour when item?.kind != ItemKind.text => null,
        Tray.place when item == null => null,
        Tray.titleStyle when _selected != 1 || !zine.pageFullBleed(1) => null,
        final t => t,
      };

  /// The photo the photo tools change: the selected box's, else the page's.
  Photo? get photo => item != null ? item!.photo : (photoCapable(_selected) ? page.photo : null);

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

  /// Opens a tab. A selected box stays selected only on its own tab. A page
  /// without words or photo of its own offers its first box instead.
  void setTab(EditorTab tab) {
    final kind = item?.kind;
    final keep = (tab == EditorTab.photo && kind == ItemKind.photo) || (tab == EditorTab.text && kind == ItemKind.text);
    if (!keep) {
      _itemId = switch (tab) {
        EditorTab.text when wordsField(_selected) == null => _firstBox(ItemKind.text),
        EditorTab.photo when !photoCapable(_selected) => _firstBox(ItemKind.photo),
        _ => null,
      };
    }
    _tab = tab;
    _tray = null;
    _stickerId = null;
    _photoPicked = false;
    _history.breakCoalescing();
    notifyListeners();
  }

  String? _firstBox(ItemKind kind) => page.items.where((it) => it.kind == kind && !it.parked).firstOrNull?.id;

  void openTray(Tray? tray) {
    if (tray == Tray.draw) {
      _itemId = null;
      _stickerId = null;
    }
    _tray = tray;
    _history.breakCoalescing();
    notifyListeners();
  }

  /// Back closes one thing at a time. False when nothing was open.
  bool closeOne() {
    if (tray == null && _itemId == null && _stickerId == null) return false;
    if (tray != null) {
      openTray(null);
    } else {
      _stickerId != null ? selectSticker(_selected, null) : selectItem(_selected, null);
    }
    return true;
  }

  void select(int p) {
    if (p == _selected) return;
    _itemId = null;
    _stickerId = null;
    if (_tray != Tray.draw) _tray = null; // drawing goes on over the next page
    _photoPicked = false;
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
    return syncSpan(z.copyWith(pages: pages), p);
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
    _syncTitleInk();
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

  PageStyle get style => pageStyleOf(zine, _selected);

  /// Sets what the selected inner page holds, and points at its first empty
  /// photo space.
  void setStyle(PageStyle style) {
    if (this.style == style) return;
    _itemId = null;
    _stickerId = null;
    final next = core.setPageStyle(zine, _selected, style);
    if (next.pages[_selected - 1].photo != null) {
      _itemId = companionsOf(next.pages[_selected - 1]).where((it) => it.photo == null).firstOrNull?.id;
    }
    _commit(next);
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

  /// Puts photo [imageId] on page [p], keeping the Fill/Fit choice and the look.
  void setPhoto(int p, String imageId) {
    final old = zine.pages[p - 1];
    final photo = newPhoto(imageId).copyWith(mode: old.photo?.mode, look: old.photo?.look);
    _selected = p;
    _history.breakCoalescing();
    _commit(_withPage(zine, p, old.copyWith(photo: photo)));
  }

  /// Removes the photo. Its file stays until the editor closes (undo).
  void removePhoto() {
    if (item != null) return updateItem((it) => it.copyWith(clearPhoto: true));
    if (page.photo == null) return;
    _commit(_withPage(zine, _selected, page.copyWith(clearPhoto: true)));
  }

  Photo _clamped(int p, Photo photo) {
    final src = imageSize(photo.imageId);
    if (src == null) return photo;
    final slot = boxesOf(zine, p).photo;
    if (slot == null) return photo;
    final r = resolvePhoto(slot, photo, src.w, src.h);
    return photo.copyWith(panX: r.panX, panY: r.panY);
  }

  /// The photo's position on a 0 to 100 scale per axis (50 is centred), or
  /// null when there is no photo to place. An axis with no room to move reads 50.
  ({double x, double y})? photoPosition() {
    final lim = _panLimits();
    if (lim == null) return null;
    double scale(double pan, double l) => l > 1e-6 ? (50 + (pan / l) * 50).clamp(0.0, 100.0) : 50.0;
    return (x: scale(photo!.panX, lim.x), y: scale(photo!.panY, lim.y));
  }

  /// Moves the photo to [x] and/or [y] on the 0 to 100 scale (live, like the other sliders).
  void setPhotoPosition({double? x, double? y}) {
    final lim = _panLimits();
    if (lim == null) return;
    editPhoto(
      (p) => p.copyWith(
        panX: x == null ? null : ((x - 50) / 50) * lim.x,
        panY: y == null ? null : ((y - 50) / 50) * lim.y,
      ),
      live: true,
    );
  }

  /// Where [photo] sits on the page, in mm.
  Box? get photoSlot {
    final size = zinePageSize(zine);
    final it = item;
    if (it != null) return contentBox(it, size.widthMm, size.heightMm);
    return boxesOf(zine, _selected).photo;
  }

  /// Dots per inch [photo] prints at.
  double? get photoDpi {
    final src = photo == null ? null : imageSize(photo!.imageId);
    final slot = photoSlot;
    return src == null || slot == null ? null : resolvePhoto(slot, photo!, src.w, src.h).dpi;
  }

  ({double x, double y})? _panLimits() {
    final src = photo == null ? null : imageSize(photo!.imageId);
    final slot = photoSlot;
    return src == null || slot == null ? null : panLimitFractions(slot, photo!, src.w, src.h);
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
    if (photo == null || photo!.mode == mode) return;
    editPhoto((p) => p.copyWith(mode: mode, panX: 0, panY: 0));
  }

  void quarterTurn(int dir) => editPhoto((p) => p.copyWith(quarter: ((p.quarter + dir) % 4 + 4) % 4));

  void resetPhoto() => editPhoto((p) => p.copyWith(zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0));

  /// Changes [photo], in the selected box or on the page.
  void editPhoto(Photo Function(Photo) f, {bool live = false}) =>
      item == null ? _photoEdit(f, live: live) : updateItem((it) => it.photo == null ? it : it.copyWith(photo: f(it.photo!)), live: live);

  // ------------------------------------------------------------ photo looks

  void setLook(LookSettings look, {bool live = false}) => editPhoto((p) => p.copyWith(look: look), live: live);

  /// How many photos the zine shows; one across two pages counts once.
  int get photoCount {
    var n = 0;
    for (var p = 1; p <= zine.pageCount; p++) {
      final page = zine.pages[p - 1];
      if (photoCapable(p) && page.photo != null && !(isSpanSpread(zine, p) && p.isOdd)) n++;
      n += page.items.where((it) => it.photo != null && !it.parked).length;
    }
    return n;
  }

  /// One look on every photo in the zine, as one undo step.
  void setLookEverywhere(LookSettings look) {
    _history.breakCoalescing();
    _commit(zine.copyWith(pages: [
      for (final p in zine.pages)
        p.copyWith(
          photo: p.photo?.copyWith(look: look),
          items: [for (final it in p.items) it.photo == null ? it : it.copyWith(photo: it.photo!.copyWith(look: look))],
        ),
    ]));
  }

  // ------------------------------------------------------------ stickers

  String? _stickerId;

  /// The sticker being moved, on the selected page.
  Sticker? get sticker => page.stickers.where((s) => s.id == _stickerId).firstOrNull;

  double get _aspect {
    final size = zinePageSize(zine);
    return size.widthMm / size.heightMm;
  }

  void selectSticker(int p, String? id) {
    if (p == _selected && id == _stickerId) return;
    select(p);
    _stickerId = id;
    _itemId = null;
    _tray = null;
    _photoPicked = false;
    if (id != null) _tab = EditorTab.page;
    _history.breakCoalescing();
    notifyListeners();
  }

  /// Adds a sticker and selects it; the tray stays open for the next one.
  void addSticker(String kind) => _addSticker(newSticker(kind, uid('s'), page.stickers.length, _aspect));

  void copySticker() {
    final s = sticker;
    if (s != null) _addSticker(moveSticker(s.copyWith(id: uid('s')), 0.05, 0.04));
  }

  void _addSticker(Sticker s) {
    _history.breakCoalescing();
    _stickerId = s.id;
    _itemId = null;
    _commit(_withPage(zine, _selected, page.copyWith(stickers: [...page.stickers, s])));
  }

  void removeSticker() {
    final id = _stickerId;
    _stickerId = null;
    _tray = null;
    _commit(_withPage(zine, _selected, page.copyWith(stickers: [for (final s in page.stickers) if (s.id != id) s])));
  }

  /// Puts the selected sticker on top of the others.
  void stickerToFront() {
    final top = sticker;
    if (top == null || page.stickers.last.id == top.id) return;
    _commit(_withPage(zine, _selected, page.copyWith(stickers: [for (final s in page.stickers) if (s.id != top.id) s, top])));
  }

  /// Changes the selected sticker. [live] is a drag, pinch or slider move;
  /// [endLive] makes it one undo step.
  void updateSticker(Sticker Function(Sticker) f, {bool live = false}) {
    final id = _stickerId;
    final next = _withPage(zine, _selected, page.copyWith(stickers: [for (final s in page.stickers) s.id == id ? f(s) : s]));
    if (!live) return _commit(next);
    _history.replace(next);
    notifyListeners();
  }

  // ------------------------------------------------------------ drawing

  DrawingPen _pen = const DrawingPen();
  DrawingPen get pen => _pen;
  set pen(DrawingPen pen) {
    _pen = pen;
    notifyListeners();
  }

  /// A finished line on page [p].
  void addStroke(int p, Stroke stroke) {
    _history.breakCoalescing();
    final pg = zine.pages[p - 1];
    _commit(_withPage(zine, p, pg.copyWith(drawing: [...pg.drawing, stroke])));
  }

  /// Rubs out the lines under a point of page [p], live. True when one went.
  bool rubOut(int p, double fx, double fy) {
    final pg = zine.pages[p - 1];
    final left = eraseAt(pg.drawing, fx, fy, _aspect);
    if (identical(left, pg.drawing)) return false;
    _history.replace(_withPage(zine, p, pg.copyWith(drawing: left)));
    notifyListeners();
    return true;
  }

  double clampZoom(double z) => math.min(photoLimits.zoomMax, math.max(photoLimits.zoomMin, z));

  // ------------------------------------------------------------ added items

  String? _itemId;

  /// The added text or photo being edited, on the selected page.
  PageItem? get item => page.items.where((it) => it.id == _itemId && !it.parked).firstOrNull;

  /// The selected box is one of the places of the page's photo layout: its
  /// photo moves inside it, the box itself stays.
  bool get inLayout => item != null && placeInLayout(_selected, item!);
  bool placeInLayout(int p, PageItem it) => companionsOf(zine.pages[p - 1]).any((c) => c.id == it.id);

  void selectItem(int p, String? id) {
    if (p == _selected && id == _itemId && _stickerId == null) return;
    select(p);
    _itemId = id;
    _stickerId = null;
    _tray = null;
    _photoPicked = false;
    _followItem();
    _history.breakCoalescing();
    notifyListeners();
  }

  /// The drawer shows the tools of the selected box.
  void _followItem() {
    final kind = item?.kind;
    if (kind != null) _tab = kind == ItemKind.photo ? EditorTab.photo : EditorTab.text;
  }

  String addItem(ItemKind kind, {Frac? at}) {
    final f = at ?? freeFrac(kind);
    return _add(PageItem(id: uid('x'), kind: kind, x: f.x, y: f.y, w: f.w, h: f.h));
  }

  /// The same box again, a little lower and to the right.
  void copyItem() {
    final it = item;
    if (it == null) return;
    final json = it.toJson()..['id'] = uid('x');
    _add(PageItem.fromJson(json).copyWith(frac: moveFrac(it.frac, 0.05, 0.04, inside: !it.unbound), clearSlot: true));
  }

  String _add(PageItem added) {
    _history.breakCoalescing();
    _commit(_withPage(zine, _selected, page.copyWith(items: [...page.items, added])));
    _itemId = added.id;
    _stickerId = null;
    _tray = null;
    _followItem();
    notifyListeners();
    return added.id;
  }

  void removeItem() {
    final id = _itemId;
    if (id == null) return;
    _itemId = null;
    _tray = null;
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
      updateItem((it) => it.copyWith(photo: newPhoto(imageId).copyWith(mode: it.photo?.mode, look: it.photo?.look)), id: id, p: p);

  // ------------------------------------------------------------ backgrounds

  void setPageBackground(PageBackground bg) {
    if (page.background == bg) return;
    _commit(_withPage(zine, _selected, page.copyWith(background: bg)));
  }

  void setPaper(Paper paper) {
    if (zine.paper == paper) return;
    _commit(withPaper(zine, paper));
  }

  /// Moves an inner page to another place; the selection goes with it.
  void movePageTo(int from, int to) {
    final next = movePage(zine, from, to);
    if (identical(next, zine)) return;
    _itemId = null;
    _stickerId = null;
    _tray = null;
    _selected = to;
    _history.breakCoalescing();
    _commit(next);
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

  /// The photo of the selected page can run to the edges; several photos on a
  /// page always keep the margins.
  bool get canBleed => photoCapable(_selected) && page.photoLayout == null;
  bool get bleeds => canBleed && zine.pageFullBleed(_selected);

  /// Edge to edge or margins for the selected page only.
  void setPageBleed(bool on) {
    if (zine.pageFullBleed(_selected) == on) return;
    _commit(syncSpan(zine.withPageBleed(_selected, on), _selected));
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

  /// Colour of a title written on the photo; null follows the photo again.
  void setTitleInk(TitleInk? ink) {
    if (ink != null) return _commit(zine.withTitleInk(ink, fixed: true));
    _inkSeen = '';
    _commit(zine.withTitleInk(zine.titleInkOrDefault, fixed: false));
  }

  /// What the automatic title colour depends on.
  String get _inkSource => jsonEncode([zine.pages.first.photo?.toJson(), zine.pageFullBleed(1), zine.titleStyleOrDefault.key, zine.paper.key, zine.format.key]);

  /// The source last looked at, so typing a title never recolours an older cover.
  String _inkSeen = '';
  Future<void>? _inkCheck;

  /// After a change to the cover photo: black words on a light photo, white on a dark one (#249).
  void _syncTitleInk() {
    final source = _inkSource;
    if (source == _inkSeen) return;
    _inkSeen = source;
    if (pixelsUnderTitle == null || zine.titleInkFixed == true || !zine.pageFullBleed(1)) return;
    late final Future<void> check;
    check = _matchTitleInk(source).whenComplete(() {
      if (identical(_inkCheck, check)) _inkCheck = null;
    });
    _inkCheck = check;
  }

  Future<void> _matchTitleInk(String source) async {
    final List<int>? pixels;
    try {
      pixels = await pixelsUnderTitle!(zine);
    } catch (e) {
      debugPrint('[editor] title colour check failed: $e');
      return;
    }
    // A later change to the cover runs its own check.
    if (pixels == null || _closed || source != _inkSource || zine.titleInkFixed == true) return;
    final ink = inkOn(meanLuminance(pixels));
    if (ink == zine.titleInkOrDefault) return;
    _history.amend((z) => z.withTitleInk(ink, fixed: false));
    _changed();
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
    _inkSeen = _inkSource; // the step holds the colour it had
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
    if (_inkCheck != null) await _inkCheck; // so a cover is saved with its colour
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

  /// Saves, then leaves undo to [memory]. Without one, deletes the photo files
  /// no page uses any more.
  Future<void> close() async {
    await flush();
    _closed = true;
    if (memory != null) return memory!.keep(_history, _photosSeen);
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
