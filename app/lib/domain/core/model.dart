// Zine data model. Dart port of web/src/core/model.ts (M2).
// Immutable classes that read and write the same JSON as the web (D13a).

import 'dart:math' as math;

import 'config.dart';
import 'decor.dart';
import 'imposition.dart';
import 'items.dart';
import 'layout.dart';
import 'looks.dart';
import 'rich_text.dart';

enum ZineLayout {
  photoLeft('photo-left'),
  textLeft('text-left');

  const ZineLayout(this.key);
  final String key;

  static ZineLayout parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown layout: $key'));

  String toJson() => key;
}

/// Cover title over a full-bleed photo: hollow white outline, solid white,
/// hidden, or dark on a white label. New zines get the label; zines from before
/// it have none stored and keep the outline.
enum TitleStyle {
  outline('outline'),
  white('white'),
  none('none'),
  label('label');

  const TitleStyle(this.key);
  final String key;

  static TitleStyle parse(String? key) => values.firstWhere((v) => v.key == key, orElse: () => outline);
}

/// Colour of a cover title written straight on the photo (#249).
enum TitleInk {
  white('white'),
  black('black');

  const TitleInk(this.key);
  final String key;

  static TitleInk parse(String? key) => values.firstWhere((v) => v.key == key, orElse: () => white);
}

enum TextMode {
  caption('caption'),
  full('full'),
  blank('blank');

  const TextMode(this.key);
  final String key;

  static TextMode parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown text mode: $key'));

  String toJson() => key;
}

enum BackMode {
  blank('blank'),
  text('text');

  const BackMode(this.key);
  final String key;

  static BackMode parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown back mode: $key'));

  String toJson() => key;
}

/// A page's background: inherit the zine default, or override the pattern.
enum PageBackground {
  inherit('inherit', null),
  none('none', PatternKey.none),
  squares('squares', PatternKey.squares),
  dots('dots', PatternKey.dots);

  const PageBackground(this.key, this.pattern);
  final String key;
  final PatternKey? pattern;

  static PageBackground parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown page background: $key'));

  String toJson() => key;
}

class Photo implements PhotoTransform {
  const Photo({
    required this.imageId,
    required this.mode,
    required this.zoom,
    required this.quarter,
    required this.fine,
    required this.panX,
    required this.panY,
    this.look = const LookSettings(),
  });

  factory Photo.fromJson(Map<String, dynamic> json) => Photo(
        imageId: json['imageId'] as String,
        mode: PhotoMode.parse(json['mode'] as String),
        zoom: (json['zoom'] as num).toDouble(),
        quarter: (json['quarter'] as num).toDouble(),
        fine: (json['fine'] as num).toDouble(),
        panX: (json['panX'] as num).toDouble(),
        panY: (json['panY'] as num).toDouble(),
        look: LookSettings.fromJson(json),
      );

  final String imageId;
  @override
  final PhotoMode mode;
  @override
  final double zoom;
  @override
  final double quarter;
  @override
  final double fine;
  @override
  final double panX;
  @override
  final double panY;
  final LookSettings look; // stored beside the other fields

  /// Names the finished picture: the photo, with its look when it has one.
  String get pictureKey => look.look == null ? imageId : '$imageId$lookMark${look.key}';

  Photo copyWith({String? imageId, PhotoMode? mode, double? zoom, double? quarter, double? fine, double? panX, double? panY, LookSettings? look}) =>
      Photo(
        imageId: imageId ?? this.imageId,
        mode: mode ?? this.mode,
        zoom: zoom ?? this.zoom,
        quarter: quarter ?? this.quarter,
        fine: fine ?? this.fine,
        panX: panX ?? this.panX,
        panY: panY ?? this.panY,
        look: look ?? this.look,
      );

  Map<String, Object?> toJson() =>
      {'imageId': imageId, 'mode': mode.key, 'zoom': zoom, 'quarter': quarter, 'fine': fine, 'panX': panX, 'panY': panY, ...look.toJson()};
}

/// Between a photo's id and its look in [Photo.pictureKey]; no id has one.
const lookMark = '|';

class Page {
  const Page({
    required this.photo,
    required this.title,
    required this.textMode,
    required this.caption,
    required this.body,
    required this.backMode,
    required this.backText,
    required this.background,
    this.textSize = TextSize.medium,
    this.textStyle,
    this.items = const [],
    this.kind,
    this.bleed,
    this.photoLayout,
    this.stickers = const [],
    this.drawing = const [],
  });

  factory Page.fromJson(Map<String, dynamic> json) => Page(
        photo: json['photo'] == null ? null : Photo.fromJson((json['photo'] as Map).cast<String, dynamic>()),
        title: json['title'] as String,
        textMode: TextMode.parse(json['textMode'] as String),
        caption: json['caption'] as String,
        body: json['body'] as String,
        backMode: BackMode.parse(json['backMode'] as String),
        backText: json['backText'] as String,
        background: PageBackground.parse(json['background'] as String),
        textSize: TextSize.parse(json['textSize'] as String?),
        textStyle: json['textStyle'] == null ? null : TextBlockStyle.fromJson((json['textStyle'] as Map).cast<String, dynamic>()),
        items: [for (final i in (json['items'] as List?) ?? const []) PageItem.fromJson((i as Map).cast<String, dynamic>())],
        kind: json['kind'] == null ? null : PageRole.parse(json['kind'] as String),
        bleed: json['bleed'] as bool?,
        photoLayout: PhotoLayout.parse(json['photoLayout'] as String?),
        stickers: [for (final s in (json['stickers'] as List?) ?? const []) Sticker.fromJson((s as Map).cast<String, dynamic>())],
        drawing: [for (final s in (json['drawing'] as List?) ?? const []) Stroke.fromJson((s as Map).cast<String, dynamic>())],
      );

  final Photo? photo; // photo + cover pages
  final String title; // cover
  final TextMode textMode;
  final String caption;
  final String body;
  final BackMode backMode; // back cover
  final String backText;
  final PageBackground background; // page override
  final TextSize textSize; // full-page text size; stored only when not medium
  final TextBlockStyle? textStyle; // alignment, font, bold/italic/underline; null = plain
  final List<PageItem> items; // extra text and photos on top of the page (#93)
  final PageRole? kind; // page chosen as photo or text; null = as the layout says
  final bool? bleed; // photo edge to edge on this page; null = the zine's setting
  final PhotoLayout? photoLayout; // several photos on this page; null = one
  final List<Sticker> stickers; // stickers, tape, stamps and letters, on top of the items (#230)
  final List<Stroke> drawing; // finger drawing, on top of everything (#230)

  Page copyWith({
    Photo? photo,
    bool clearPhoto = false,
    String? title,
    TextMode? textMode,
    String? caption,
    String? body,
    BackMode? backMode,
    String? backText,
    PageBackground? background,
    TextSize? textSize,
    TextBlockStyle? textStyle,
    bool clearTextStyle = false,
    List<PageItem>? items,
    PageRole? kind,
    bool clearKind = false,
    bool? bleed,
    bool clearBleed = false,
    PhotoLayout? photoLayout,
    bool clearPhotoLayout = false,
    List<Sticker>? stickers,
    List<Stroke>? drawing,
  }) =>
      Page(
        photo: clearPhoto ? null : (photo ?? this.photo),
        title: title ?? this.title,
        textMode: textMode ?? this.textMode,
        caption: caption ?? this.caption,
        body: body ?? this.body,
        backMode: backMode ?? this.backMode,
        backText: backText ?? this.backText,
        background: background ?? this.background,
        textSize: textSize ?? this.textSize,
        textStyle: clearTextStyle ? null : (textStyle ?? this.textStyle),
        items: items ?? this.items,
        kind: clearKind ? null : (kind ?? this.kind),
        bleed: clearBleed ? null : (bleed ?? this.bleed),
        photoLayout: clearPhotoLayout ? null : (photoLayout ?? this.photoLayout),
        stickers: stickers ?? this.stickers,
        drawing: drawing ?? this.drawing,
      );

  Map<String, Object?> toJson() => {
        'photo': photo?.toJson(),
        'title': title,
        'textMode': textMode.key,
        'caption': caption,
        'body': body,
        'backMode': backMode.key,
        'backText': backText,
        'background': background.key,
        if (textSize != TextSize.medium) 'textSize': textSize.key,
        if (textStyle != null) 'textStyle': textStyle!.toJson(),
        if (items.isNotEmpty) 'items': [for (final i in items) i.toJson()],
        if (kind != null) 'kind': kind!.key,
        if (bleed != null) 'bleed': bleed,
        if (photoLayout != null) 'photoLayout': photoLayout!.name,
        if (stickers.isNotEmpty) 'stickers': [for (final s in stickers) s.toJson()],
        if (drawing.isNotEmpty) 'drawing': [for (final s in drawing) s.toJson()],
      };
}

/// A zine's stored background settings. Every field may be missing on zines
/// saved before backgrounds existed (or partly filled ones); defaults fill in.
class BackgroundOverrides {
  const BackgroundOverrides({this.pattern, this.spacingMm, this.color, this.opacity, this.photoMat});

  factory BackgroundOverrides.fromJson(Map<String, dynamic> json) => BackgroundOverrides(
        pattern: json['pattern'] == null ? null : PatternKey.parse(json['pattern'] as String),
        spacingMm: (json['spacingMm'] as num?)?.toDouble(),
        color: json['color'] == null ? null : InkKey.parse(json['color'] as String),
        opacity: (json['opacity'] as num?)?.toDouble(),
        photoMat: json['photoMat'] == null ? null : PhotoMat.parse(json['photoMat'] as String),
      );

  factory BackgroundOverrides.of(BackgroundSettings s) =>
      BackgroundOverrides(pattern: s.pattern, spacingMm: s.spacingMm, color: s.color, opacity: s.opacity, photoMat: s.photoMat);

  final PatternKey? pattern;
  final double? spacingMm;
  final InkKey? color;
  final double? opacity;
  final PhotoMat? photoMat;

  Map<String, Object?> toJson() => {
        if (pattern != null) 'pattern': pattern!.key,
        if (spacingMm != null) 'spacingMm': spacingMm,
        if (color != null) 'color': color!.key,
        if (opacity != null) 'opacity': opacity,
        if (photoMat != null) 'photoMat': photoMat!.key,
      };
}

class Zine {
  const Zine({
    required this.id,
    required this.name,
    required this.nameLinked,
    required this.format,
    required this.pageCount,
    required this.paper,
    required this.layout,
    required this.background,
    required this.pages,
    required this.createdAt,
    required this.updatedAt,
    this.sample,
    this.fullBleed,
    this.titleStyle,
    this.titleInk,
    this.titleInkFixed,
    this.swappedSpreads,
    this.spanSpreads,
  });

  factory Zine.fromJson(Map<String, dynamic> json) => Zine(
        id: json['id'] as String,
        name: json['name'] as String,
        nameLinked: json['nameLinked'] as bool,
        format: ZineFormat.parse(json['format'] as String),
        pageCount: json['pageCount'] as int,
        paper: Paper.parse(json['paper'] as String),
        layout: ZineLayout.parse(json['layout'] as String),
        background:
            json['background'] == null ? null : BackgroundOverrides.fromJson((json['background'] as Map).cast<String, dynamic>()),
        pages: [for (final p in json['pages'] as List) Page.fromJson((p as Map).cast<String, dynamic>())],
        createdAt: json['createdAt'] as int,
        updatedAt: json['updatedAt'] as int,
        sample: json['sample'] as bool?,
        fullBleed: json['fullBleed'] as bool?,
        titleStyle: json['titleStyle'] == null ? null : TitleStyle.parse(json['titleStyle'] as String),
        titleInk: json['titleInk'] == null ? null : TitleInk.parse(json['titleInk'] as String),
        titleInkFixed: json['titleInkFixed'] as bool?,
        swappedSpreads: (json['swappedSpreads'] as List?)?.cast<int>(),
        spanSpreads: (json['spanSpreads'] as List?)?.cast<int>(),
      );

  final String id;
  final String name;
  final bool nameLinked; // name follows the cover title until renamed
  final ZineFormat format;
  final int pageCount;
  final Paper paper;
  final ZineLayout layout;
  final BackgroundOverrides? background; // missing on zines made before backgrounds existed
  final List<Page> pages;
  final int createdAt;
  final int updatedAt;
  final bool? sample;
  final bool? fullBleed; // photos run edge to edge, no margins; null = false
  final TitleStyle? titleStyle; // cover title over a full-bleed photo; null = outline
  final TitleInk? titleInk; // colour of an outline or white-style title; null = white
  final bool? titleInkFixed; // the colour was picked by hand; null = it follows the cover photo
  final List<int>? swappedSpreads; // left page numbers of spreads with photo/text sides flipped
  final List<int>? spanSpreads; // left page numbers of spreads where one photo runs across both pages

  bool get isFullBleed => fullBleed == true;
  TitleStyle get titleStyleOrDefault => titleStyle ?? TitleStyle.outline;
  TitleInk get titleInkOrDefault => titleInk ?? TitleInk.white;

  /// True when page [pageNumber]'s photo runs edge to edge: its own choice, else the zine's.
  bool pageFullBleed(int pageNumber) =>
      (pageNumber >= 1 && pageNumber <= pages.length ? pages[pageNumber - 1].bleed : null) ?? isFullBleed;

  static Page _filled(Page p) => p.photo?.mode == PhotoMode.fit
      ? p.copyWith(photo: p.photo!.copyWith(mode: PhotoMode.fill, panX: 0, panY: 0))
      : p;

  /// Edge to edge or margins for one page, or for both pages under a photo that
  /// runs across them. Edge to edge always fills, so Fit goes back to Fill.
  Zine withPageBleed(int pageNumber, bool on) {
    final next = List<Page>.of(pages);
    final left = spreadLeft(this, pageNumber);
    for (final p in isSpanSpread(this, pageNumber) ? [left, left + 1] : [pageNumber]) {
      final page = next[p - 1].copyWith(bleed: on);
      next[p - 1] = on ? _filled(page) : page;
    }
    return copyWith(pages: next);
  }

  /// Turn full-bleed on or off for the whole zine, clearing every page's own choice.
  Zine withFullBleed(bool on) {
    final cleared = [for (final p in pages) p.copyWith(clearBleed: true)];
    if (!on) return copyWith(clearFullBleed: true, pages: cleared);
    return copyWith(fullBleed: true, pages: [for (final p in cleared) _filled(p)]);
  }

  /// The same zine with the cover title in [ink]. [fixed] keeps it when the photo changes.
  Zine withTitleInk(TitleInk ink, {required bool fixed}) => copyWith(titleInk: ink, titleInkFixed: fixed);

  Zine copyWith({
    String? id,
    String? name,
    bool? nameLinked,
    ZineFormat? format,
    int? pageCount,
    Paper? paper,
    ZineLayout? layout,
    BackgroundOverrides? background,
    bool clearBackground = false,
    List<Page>? pages,
    int? createdAt,
    int? updatedAt,
    bool? fullBleed,
    TitleStyle? titleStyle,
    bool clearTitleStyle = false,
    TitleInk? titleInk,
    bool? titleInkFixed,
    bool clearFullBleed = false,
    List<int>? swappedSpreads,
    List<int>? spanSpreads,
  }) =>
      Zine(
        id: id ?? this.id,
        name: name ?? this.name,
        nameLinked: nameLinked ?? this.nameLinked,
        format: format ?? this.format,
        pageCount: pageCount ?? this.pageCount,
        paper: paper ?? this.paper,
        layout: layout ?? this.layout,
        background: clearBackground ? null : (background ?? this.background),
        pages: pages ?? this.pages,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        sample: sample,
        fullBleed: clearFullBleed ? null : (fullBleed ?? this.fullBleed),
        // A label is what new zines start with, so it is kept for the next full-page cover.
        titleStyle: clearTitleStyle || (clearFullBleed && this.titleStyle != TitleStyle.label) ? null : (titleStyle ?? this.titleStyle),
        // White and automatic are what a zine without the fields has, so they are not stored.
        titleInk: (titleInk ?? this.titleInk) == TitleInk.black ? TitleInk.black : null,
        titleInkFixed: (titleInkFixed ?? this.titleInkFixed) == true ? true : null,
        // An empty list clears it.
        swappedSpreads: swappedSpreads == null ? this.swappedSpreads : (swappedSpreads.isEmpty ? null : swappedSpreads),
        spanSpreads: spanSpreads == null ? this.spanSpreads : (spanSpreads.isEmpty ? null : spanSpreads),
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'nameLinked': nameLinked,
        'format': format.key,
        'pageCount': pageCount,
        'paper': paper.key,
        'layout': layout.key,
        if (background != null) 'background': background!.toJson(),
        'pages': [for (final p in pages) p.toJson()],
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        if (sample != null) 'sample': sample,
        if (fullBleed != null) 'fullBleed': fullBleed,
        if (titleStyle != null) 'titleStyle': titleStyle!.key,
        if (titleInk != null) 'titleInk': titleInk!.key,
        if (titleInkFixed != null) 'titleInkFixed': titleInkFixed,
        if (swappedSpreads != null) 'swappedSpreads': swappedSpreads,
        if (spanSpreads != null) 'spanSpreads': spanSpreads,
      };
}

/// The clock and id source, injectable so tests and fixtures are
/// deterministic (D11g). Defaults reproduce the demo's behaviour.
class ModelDeps {
  const ModelDeps({this.now, this.newId});

  final int Function()? now;
  final String Function()? newId;
}

final _random = math.Random();

String uid([String prefix = 'z']) {
  const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
  final rnd = String.fromCharCodes(List.generate(6, (_) => digits.codeUnitAt(_random.nextInt(36))));
  return '$prefix${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}$rnd';
}

int _nowOf(ModelDeps deps) => (deps.now ?? () => DateTime.now().millisecondsSinceEpoch)();
String _idOf(ModelDeps deps) => (deps.newId ?? () => uid('z'))();

Page newPage() => const Page(
      photo: null,
      title: '',
      textMode: TextMode.caption,
      caption: '',
      body: '',
      backMode: BackMode.blank,
      backText: '',
      background: PageBackground.inherit,
    );

Photo newPhoto(String imageId) =>
    Photo(imageId: imageId, mode: PhotoMode.fill, zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0);

class CreateZineOptions {
  const CreateZineOptions({required this.format, required this.pageCount, required this.paper, this.name, this.background = PatternKey.none});

  factory CreateZineOptions.fromJson(Map<String, dynamic> json) => CreateZineOptions(
        format: ZineFormat.parse(json['format'] as String),
        pageCount: json['pageCount'] as int,
        paper: Paper.parse(json['paper'] as String),
        name: json['name'] as String?,
        background: json['background'] == null ? PatternKey.none : PatternKey.parse(json['background'] as String),
      );

  final ZineFormat format;
  final int pageCount;
  final Paper paper;
  final String? name;
  final PatternKey background;
}

Zine createZine(CreateZineOptions options, [ModelDeps deps = const ModelDeps()]) {
  final now = _nowOf(deps);
  final trimmed = (options.name ?? '').trim();
  final finalName = trimmed.isNotEmpty ? trimmed : 'Untitled zine';
  final pages = [for (var i = 0; i < options.pageCount; i++) i == 0 ? newPage().copyWith(title: trimmed) : newPage()];
  return Zine(
    id: _idOf(deps),
    name: finalName,
    nameLinked: true,
    format: options.format,
    pageCount: options.pageCount,
    paper: options.paper,
    layout: ZineLayout.photoLeft,
    titleStyle: TitleStyle.label,
    background: BackgroundOverrides.of(background.defaults.copyWith(pattern: options.background)),
    pages: pages,
    createdAt: now,
    updatedAt: now,
  );
}

/// Role of a 1-based page number for a page count and layout.
PageRole pageRoleOf(int pageCount, ZineLayout layout, int pageNumber, [List<int>? swappedSpreads]) {
  if (pageNumber == 1) return PageRole.cover;
  if (pageNumber == pageCount) return PageRole.back;
  final isLeft = pageNumber % 2 == 0;
  final photoLeft = layout != ZineLayout.textLeft;
  final flipped = swappedSpreads?.contains(pageNumber - pageNumber % 2) ?? false;
  return (isLeft == photoLeft) != flipped ? PageRole.photo : PageRole.text;
}

/// Role of a 1-based page number: cover | photo | text | back.
PageRole pageRole(Zine zine, int pageNumber) {
  final chosen = pageNumber > 1 && pageNumber <= zine.pageCount && pageNumber <= zine.pages.length;
  var own = chosen ? zine.pages[pageNumber - 1].kind : null;
  // The last page is the back cover unless it was made a photo page.
  if (pageNumber == zine.pageCount && own != PageRole.photo) own = null;
  return own ?? pageRoleOf(zine.pageCount, zine.layout, pageNumber, zine.swappedSpreads);
}

/// The "Full-screen photos" template: every page, both covers included, is an edge-to-edge photo.
Zine photoTemplate(Zine zine) {
  var next = zine.withFullBleed(true);
  for (var p = 2; p <= next.pageCount; p++) {
    next = setPageKind(next, p, PageRole.photo);
  }
  return next;
}

/// Make one inner page a photo or a text page, whatever the layout. The last
/// page can become a photo page; anything else makes it the back cover again.
/// Nothing on the page is thrown away, so switching back brings it all back.
Zine setPageKind(Zine zine, int pageNumber, PageRole kind) {
  if (pageNumber <= 1 || pageNumber > zine.pageCount) return zine;
  if (pageNumber == zine.pageCount) {
    final pages = List<Page>.of(zine.pages);
    final photo = kind == PageRole.photo;
    if (!photo && zine.pages[pageNumber - 1].kind == null) return zine;
    pages[pageNumber - 1] = pages[pageNumber - 1].copyWith(kind: photo ? PageRole.photo : null, clearKind: !photo);
    return zine.copyWith(pages: pages);
  }
  if (kind != PageRole.photo && kind != PageRole.text) return zine;
  final usual = pageRoleOf(zine.pageCount, zine.layout, pageNumber, zine.swappedSpreads);
  final pages = List<Page>.of(zine.pages);
  pages[pageNumber - 1] = pages[pageNumber - 1].copyWith(kind: kind, clearKind: kind == usual);
  return zine.copyWith(pages: pages);
}

Size zinePageSize(Zine zine) => pageSize(zine.format, zine.paper);

List<List<int>> spreadsOf(Zine zine) => readingSpreads(zine.pageCount);

String formatLabel(ZineFormat format, Paper paper) {
  final paperLabel = papers[paper]?.label ?? paper.key;
  if (format == ZineFormat.mini) return '${formats[ZineFormat.mini]!.label} · $paperLabel';
  return 'Booklet · $paperLabel';
}

List<String> imageIdsOf(Zine zine) {
  final ids = <String>{}; // insertion-ordered, like a JS Set
  for (final p in zine.pages) {
    ids.addAll(pageImageIds(p));
  }
  return ids.toList();
}

/// Every photo a page uses: its own and those of added items.
Iterable<String> pageImageIds(Page p) => [
      p.photo?.imageId,
      for (final it in p.items) it.photo?.imageId,
    ].whereType<String>().where((id) => id.isNotEmpty);

/// [Photo.pictureKey] of every photo the zine shows.
List<String> pictureKeysOf(Zine zine) => {
      for (final p in zine.pages) ...[
        if (p.photo != null) p.photo!.pictureKey,
        for (final it in p.items)
          if (it.photo != null && !it.parked) it.photo!.pictureKey,
      ],
    }.toList();

/// True if page [pageNumber] (1-based) holds something that would print.
bool pageHasContent(Zine zine, int pageNumber) {
  if (pageNumber < 1 || pageNumber > zine.pages.length) return false;
  final p = zine.pages[pageNumber - 1];
  if (p.items.any((it) => it.kind == ItemKind.text ? it.text.isNotEmpty : it.photo != null && !it.parked)) return true;
  if (p.stickers.isNotEmpty || p.drawing.isNotEmpty) return true;
  return switch (pageRole(zine, pageNumber)) {
    PageRole.cover => p.photo != null || p.title.isNotEmpty,
    PageRole.photo => p.photo != null,
    PageRole.text => (p.textMode == TextMode.caption && p.caption.isNotEmpty) || (p.textMode == TextMode.full && p.body.isNotEmpty),
    PageRole.back => p.backMode == BackMode.text && p.backText.isNotEmpty,
  };
}

/// Count of pages that hold something, for the library subtitle.
int filledPageCount(Zine zine) {
  var n = 0;
  for (var p = 1; p <= zine.pages.length; p++) {
    if (pageHasContent(zine, p)) n++;
  }
  return n;
}

class FormatChange {
  const FormatChange(this.zine, this.lostPages);

  final Zine zine;

  /// Old page numbers with content that the new page count has no room for.
  final List<int> lostPages;

  Map<String, Object?> toJson() => {'zine': zine.toJson(), 'lostPages': lostPages};
}

/// Switch a zine to another format or page count. The cover stays the cover,
/// the back cover stays the back cover and inner pages keep their order:
/// growing adds blank pages before the back cover, shrinking drops inner
/// pages from the end. A mini-zine is always 8 pages.
FormatChange changeFormat(Zine zine, ZineFormat format, int pageCount) {
  final count = format == ZineFormat.mini ? 8 : pageCount;
  validatePageCount(format, count);
  final old = zine.pages;
  final innerOld = old.sublist(1, old.length - 1);
  final innerNew = count - 2;
  final inner = [
    ...innerOld.take(innerNew),
    for (var i = innerOld.length; i < innerNew; i++) newPage(),
  ];
  final lost = [
    for (var i = innerNew; i < innerOld.length; i++)
      if (pageHasContent(zine, i + 2)) i + 2,
  ];
  final swapped = [for (final left in zine.swappedSpreads ?? const <int>[]) if (left < count - 1) left];
  final span = [for (final left in zine.spanSpreads ?? const <int>[]) if (left < count - 1) left];
  return FormatChange(
      zine.copyWith(format: format, pageCount: count, pages: [old.first, ...inner, old.last], swappedSpreads: swapped, spanSpreads: span), lost);
}

/// Swap photo/text sides: flips the layout and moves page content along.
Zine swapLayout(Zine zine) {
  final pages = List<Page>.of(zine.pages);
  for (var p = 2; p < zine.pageCount; p += 2) {
    final a = p - 1;
    final b = p;
    final t = pages[a];
    pages[a] = pages[b];
    pages[b] = t;
  }
  return zine.copyWith(pages: pages, layout: zine.layout == ZineLayout.textLeft ? ZineLayout.photoLeft : ZineLayout.textLeft);
}

/// The other page of an inner spread (2 and 3, 4 and 5…); covers have none.
int partnerPage(Zine zine, int pageNumber) {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return pageNumber;
  return pageNumber.isEven ? pageNumber + 1 : pageNumber - 1;
}

/// Swap photo/text sides for the one spread holding this page; content moves with its side.
Zine swapSpread(Zine zine, int pageNumber) {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return zine;
  final left = pageNumber - pageNumber % 2;
  final pages = List<Page>.of(zine.pages);
  final t = pages[left - 1];
  pages[left - 1] = pages[left];
  pages[left] = t;
  final old = zine.swappedSpreads ?? const <int>[];
  final next = old.contains(left) ? [for (final n in old) if (n != left) n] : ([...old, left]..sort());
  return zine.copyWith(pages: pages, swappedSpreads: next);
}

/// Copy with a new id; imageIdMap renames photo references.
/// The name is cut to 60 UTF-16 code units, as on the web.
Zine duplicateZine(Zine zine, Map<String, String> imageIdMap, [ModelDeps deps = const ModelDeps()]) {
  final copyName = '${zine.name} copy';
  final now = _nowOf(deps);
  return zine.copyWith(
    id: _idOf(deps),
    name: copyName.length > 60 ? copyName.substring(0, 60) : copyName,
    nameLinked: false,
    createdAt: now,
    updatedAt: now,
    pages: [
      for (final p in zine.pages) renamePhotos(p, imageIdMap),
    ],
  );
}

/// The page with its photo references renamed by [map].
Page renamePhotos(Page p, Map<String, String> map) {
  Photo? renamed(Photo? photo) {
    final to = photo == null ? null : map[photo.imageId];
    return to == null || to.isEmpty ? photo : photo!.copyWith(imageId: to);
  }

  return p.copyWith(
    photo: renamed(p.photo),
    items: [for (final it in p.items) it.copyWith(photo: renamed(it.photo))],
  );
}

/// Change paper size; content is stored relative to the slot so it carries over.
Zine withPaper(Zine zine, Paper paper) => zine.copyWith(paper: paper);

/// The zine's background settings, filled in for zines made before backgrounds existed.
BackgroundSettings zineBackground(Zine zine) {
  final d = background.defaults;
  final o = zine.background;
  return BackgroundSettings(
    pattern: o?.pattern ?? d.pattern,
    spacingMm: o?.spacingMm ?? d.spacingMm,
    color: o?.color ?? d.color,
    opacity: o?.opacity ?? d.opacity,
    photoMat: o?.photoMat ?? d.photoMat,
  );
}

/// Effective background for one page: the zine default unless the page overrides the pattern.
BackgroundSettings pageBackground(Zine zine, int pageNumber) {
  final base = zineBackground(zine);
  final index = pageNumber - 1;
  final own = index >= 0 && index < zine.pages.length ? zine.pages[index].background : null;
  final pattern = own == null || own == PageBackground.inherit ? base.pattern : own.pattern!;
  return base.copyWith(pattern: pattern);
}

bool hasPageOverrides(Zine zine) => zine.pages.any((p) => p.background != PageBackground.inherit);

/// A number as JavaScript prints it in a string: 5 not 5.0.
String _jsNumber(double v) => v == v.truncateToDouble() && v.abs() < 1e21 ? v.toInt().toString() : v.toString();

String backgroundSummary(BackgroundSettings? bg) {
  if (bg == null || bg.pattern == PatternKey.none) return 'Plain';
  final name = background.patterns[bg.pattern]?.label ?? bg.pattern.key;
  final ink = background.colors[bg.color]?.label ?? 'Grey';
  return '$name · ${_jsNumber(bg.spacingMm)} mm · ${ink.toLowerCase()}';
}

// ---------------------------------------------------------------------------
// Several photos on a page, and one photo across two facing pages.
// ---------------------------------------------------------------------------

/// The left page number (even) of the inner spread holding a page; 0 for the covers.
int spreadLeft(Zine zine, int pageNumber) {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return 0;
  return pageNumber - pageNumber % 2;
}

bool isSpanSpread(Zine zine, int pageNumber) {
  final left = spreadLeft(zine, pageNumber);
  return left > 0 && (zine.spanSpreads?.contains(left) ?? false);
}

/// The boxes of a page as it is set now: its role, edges and photo layout.
PageBoxes boxesOf(Zine zine, int pageNumber) {
  final size = zinePageSize(zine);
  final span = isSpanSpread(zine, pageNumber) ? (pageNumber.isEven ? SpanSide.left : SpanSide.right) : null;
  return pageBoxes(pageRole(zine, pageNumber), size.widthMm, size.heightMm,
      fullBleed: zine.pageFullBleed(pageNumber),
      span: span,
      layout: span == null && pageNumber > 1 && pageNumber <= zine.pages.length ? zine.pages[pageNumber - 1].photoLayout : null);
}

/// The items that belong to a page's photo layout, in the layout's order.
List<PageItem> companionsOf(Page page) {
  final layout = page.photoLayout;
  if (layout == null) return const [];
  return [
    for (final slot in companionSlots(layout))
      ...page.items.where((it) => it.kind == ItemKind.photo && it.slot == slot && !it.parked).take(1),
  ];
}

/// One photo ([layout] null) or several on an inner page. Photos move over in
/// order; the ones the layout has no place for are parked, and come back when
/// a layout has room again.
Zine setPhotoLayout(Zine zine, int pageNumber, PhotoLayout? layout, [ModelDeps deps = const ModelDeps()]) {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount) return zine;
  final page = zine.pages[pageNumber - 1];
  if (layout == null && page.photoLayout == null) return zine;
  // Like the website: a photo box already standing in one of the places joins in.
  const places = {ItemSlot.right, ItemSlot.bottom, ItemSlot.small, ItemSlot.topRight, ItemSlot.bottomLeft, ItemSlot.bottomRight};
  bool mine(PageItem it) => it.kind == ItemKind.photo && (it.parked || places.contains(it.slot));
  final photos = page.items.where((it) => mine(it) && it.photo != null).toList();
  // A page left with one place shows a photo it has, not an empty frame.
  final first = layout == null && page.photo == null && photos.isNotEmpty ? photos.removeAt(0).photo : page.photo;
  final size = zinePageSize(zine);
  final slots = layout == null ? const <ItemSlot>[] : companionSlots(layout);
  final items = [
    // Under the boxes added by hand, which stay as they are.
    for (var i = 0; i < slots.length; i++)
      () {
        final f = slotFrac(slots[i], size.widthMm, size.heightMm);
        return i < photos.length
            ? photos[i].copyWith(frac: f, slot: slots[i], rotation: 0, parked: false, unbound: false)
            : PageItem(id: deps.newId?.call() ?? uid('i'), kind: ItemKind.photo, x: f.x, y: f.y, w: f.w, h: f.h, slot: slots[i]);
      }(),
    for (final it in photos.skip(slots.length)) it.copyWith(clearSlot: true, parked: true),
    for (final it in page.items)
      if (!mine(it)) it,
  ];
  final pages = List<Page>.of(zine.pages);
  pages[pageNumber - 1] = page.copyWith(photo: first, photoLayout: layout, clearPhotoLayout: layout == null, items: items);
  return zine.copyWith(pages: pages);
}

/// Gives both pages of the span spread holding [editedPage] the photo and the
/// edges of that page: with margins on one side only, the halves are cut at
/// different sizes and miss each other at the fold.
Zine syncSpan(Zine zine, int editedPage) {
  if (!isSpanSpread(zine, editedPage)) return zine;
  final other = partnerPage(zine, editedPage);
  final on = zine.pageFullBleed(editedPage);
  final next = zine.pageFullBleed(other) == on ? zine : zine.withPageBleed(editedPage, on);
  final photo = next.pages[editedPage - 1].photo;
  if (identical(next.pages[other - 1].photo, photo)) return next;
  final pages = List<Page>.of(next.pages);
  pages[other - 1] = pages[other - 1].copyWith(photo: photo, clearPhoto: photo == null);
  return next.copyWith(pages: pages);
}

/// Turn "one photo across both pages" on or off for the spread holding a page.
Zine setSpanSpread(Zine zine, int pageNumber, bool on) {
  final left = spreadLeft(zine, pageNumber);
  if (left == 0) return zine;
  final had = zine.spanSpreads ?? const <int>[];
  if (on == had.contains(left)) return zine;
  if (!on) return zine.copyWith(spanSpreads: [for (final n in had) if (n != left) n]);
  var next = zine;
  for (final p in [left, left + 1]) {
    next = setPhotoLayout(setPageKind(next, p, PageRole.photo), p, null);
  }
  next = next.copyWith(spanSpreads: [...had, left]..sort());
  // Start from whichever side already holds a photo.
  return syncSpan(next, next.pages[left - 1].photo != null ? left : left + 1);
}

/// What an inner page holds, as the Layout tray offers it.
enum PageStyle {
  fullPage('Full page'),
  framed('Framed'),
  stacked('Two, stacked', PhotoLayout.stacked),
  sideBySide('Side by side', PhotoLayout.sideBySide),
  bigSmall('Big and small', PhotoLayout.bigSmall),
  four('Four', PhotoLayout.four),
  across('Across both'),
  words('Words');

  const PageStyle(this.label, [this.layout]);
  final String label;
  final PhotoLayout? layout;
}

PageStyle pageStyleOf(Zine zine, int pageNumber) {
  if (isSpanSpread(zine, pageNumber)) return PageStyle.across;
  if (pageRole(zine, pageNumber) == PageRole.text) return PageStyle.words;
  final layout = zine.pages[pageNumber - 1].photoLayout;
  if (layout != null) return PageStyle.values.firstWhere((s) => s.layout == layout);
  return zine.pageFullBleed(pageNumber) ? PageStyle.fullPage : PageStyle.framed;
}

/// Sets what an inner page holds. Photos the new style has no place for are
/// parked; of two facing pages' own photos, across shows one.
Zine setPageStyle(Zine zine, int pageNumber, PageStyle style, [ModelDeps deps = const ModelDeps()]) {
  if (pageNumber <= 1 || pageNumber >= zine.pageCount || pageStyleOf(zine, pageNumber) == style) return zine;
  if (style == PageStyle.across) return setSpanSpread(zine, pageNumber, true);
  var next = setSpanSpread(zine, pageNumber, false);
  next = setPageKind(next, pageNumber, style == PageStyle.words ? PageRole.text : PageRole.photo);
  if (style != PageStyle.words) next = next.withPageBleed(pageNumber, style == PageStyle.fullPage);
  return setPhotoLayout(next, pageNumber, style.layout, deps);
}
