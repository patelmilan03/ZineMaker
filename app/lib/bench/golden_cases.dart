// The golden zines (D14e), ported from web/e2e/golden/cases.ts so Flutter
// builds exactly the zines the web builds. Not part of the app: used by the
// print tests and the on-device export check.

import 'dart:math' as math;

import '../domain/core/config.dart';
import '../domain/core/decor.dart';
import '../domain/core/items.dart';
import '../domain/core/layout.dart';
import '../domain/core/looks.dart';
import '../domain/core/model.dart';
import '../domain/core/rich_text.dart';

const testImages = ['portrait.png', 'landscape.png', 'square.png', 'small.png'];

class GoldenCase {
  const GoldenCase(this.name, this.zine, {this.test = false});

  final String name;
  final Zine zine;
  final bool test; // fold test sheet instead of content
}

const _now = 1764201600000;
ModelDeps _deps(String id) => ModelDeps(now: () => _now, newId: () => id);

// Text from the demo's sample zines, reused across the longer booklets.
const _captions = [
  'Left the house at eleven. The street was quieter than my head.',
  'Circles are squares that stopped worrying.',
  'The tide came in faster than the plan.',
  'Evening. The hills turn the colour of tea.',
  'Home by one. Shoes off, head clear.',
];
const _bodies = [
  'Some streets only make sense after dark. The bakery shutters are down, the bus stop glows like a small aquarium, and every lit window is a tiny stage. I walk until my thoughts get quiet enough to hear the city hum.',
  'A study in overlapping shapes. Pink over blue makes a colour that has no name yet. Yellow over everything makes it louder.',
  'Morning: fog on the lower field, light like milk. Counted eleven kinds of green before breakfast.',
];
const _backLines = ['Printed on a Tuesday.', 'Made with paper, scissors and patience.'];

/// A partial photo transform; null fields keep the value underneath.
class PhotoPatch {
  const PhotoPatch({this.mode, this.zoom, this.quarter, this.fine, this.panX, this.panY});

  final PhotoMode? mode;
  final double? zoom;
  final double? quarter;
  final double? fine;
  final double? panX;
  final double? panY;

  Photo apply(Photo p) => Photo(
        imageId: p.imageId,
        mode: mode ?? p.mode,
        zoom: zoom ?? p.zoom,
        quarter: quarter ?? p.quarter,
        fine: fine ?? p.fine,
        panX: panX ?? p.panX,
        panY: panY ?? p.panY,
      );
}

// Photo transforms cycled over the photo pages: Fill and Fit, turns, fine
// rotation, zoom and pan, so the photo maths is exercised on paper.
const _transforms = [
  PhotoPatch(),
  PhotoPatch(mode: PhotoMode.fit),
  PhotoPatch(quarter: 1, fine: 7.5, zoom: 1.4, panX: 0.2, panY: -0.15),
  PhotoPatch(mode: PhotoMode.fit, quarter: 3, zoom: 1.8, panX: -0.3, panY: 0.1),
  PhotoPatch(fine: -12, zoom: 2.2, panX: -0.4, panY: 0.35),
];

Photo _photo(int i, [PhotoPatch extra = const PhotoPatch()]) =>
    extra.apply(_transforms[i % _transforms.length].apply(newPhoto(testImages[i % testImages.length])));

Zine _setPage(Zine z, int pageNumber, Page Function(Page) change) {
  final pages = List<Page>.of(z.pages);
  pages[pageNumber - 1] = change(pages[pageNumber - 1]);
  return z.copyWith(pages: pages);
}

/// A filled zine: photos on photo pages, captions and full text alternating, a back line.
Zine filledZine(String name, ZineFormat format, int pageCount, Paper paper) => _filled(name, format, pageCount, paper);

Zine _filled(
  String name,
  ZineFormat format,
  int pageCount,
  Paper paper, {
  PatternKey background = PatternKey.none,
  BackgroundOverrides Function(BackgroundOverrides)? bg,
  PhotoPatch photo = const PhotoPatch(),
}) {
  var z = createZine(CreateZineOptions(format: format, pageCount: pageCount, paper: paper, name: name, background: background), _deps('z-$name'));
  if (bg != null) z = z.copyWith(background: bg(z.background!));
  var photos = 0;
  var texts = 0;
  for (var p = 1; p <= pageCount; p++) {
    if (p == 1 || (p != pageCount && p.isEven)) {
      final ph = _photo(photos++, photo);
      z = _setPage(z, p, (pg) => pg.copyWith(photo: ph));
    } else if (p == pageCount) {
      z = _setPage(z, p, (pg) => pg.copyWith(backMode: BackMode.text, backText: _backLines[pageCount % _backLines.length]));
    } else {
      final t = texts++;
      z = t.isEven
          ? _setPage(z, p, (pg) => pg.copyWith(textMode: TextMode.caption, caption: _captions[t % _captions.length]))
          : _setPage(z, p, (pg) => pg.copyWith(textMode: TextMode.full, body: _bodies[t % _bodies.length]));
    }
  }
  return z;
}

List<GoldenCase> goldenCases() {
  final cases = <GoldenCase>[];
  for (final paper in [Paper.a4, Paper.letter]) {
    cases.add(GoldenCase('mini-${paper.key}', _filled('Night Walks', ZineFormat.mini, 8, paper)));
  }
  for (final n in [8, 12, 16, 20]) {
    for (final paper in [Paper.a4, Paper.letter]) {
      cases.add(GoldenCase('booklet-$n-${paper.key}', _filled('Field Notes $n', ZineFormat.booklet, n, paper)));
    }
  }
  cases.add(GoldenCase(
    'squares-fit-booklet-8-a4',
    _filled('Soft Geometry', ZineFormat.booklet, 8, Paper.a4, background: PatternKey.squares, photo: const PhotoPatch(mode: PhotoMode.fit)),
  ));
  var dots = _filled(
    'Dots and Mats',
    ZineFormat.mini,
    8,
    Paper.letter,
    background: PatternKey.dots,
    bg: (b) => BackgroundOverrides(pattern: b.pattern, spacingMm: 4, color: InkKey.blue, opacity: 0.8, photoMat: PhotoMat.plain),
  );
  dots = _setPage(dots, 2, (pg) => pg.copyWith(photo: _photo(1, const PhotoPatch(mode: PhotoMode.fit))));
  dots = _setPage(
    dots,
    4,
    (pg) => pg.copyWith(
      photo: _photo(2, const PhotoPatch(mode: PhotoMode.fill, quarter: 1, fine: 20, zoom: 2.5, panX: 0.5, panY: -0.5)),
      background: PageBackground.squares,
    ),
  );
  dots = _setPage(dots, 6, (pg) => pg.copyWith(background: PageBackground.none));
  cases.add(GoldenCase('dots-plain-mat-mini-letter', dots));
  var text = swapLayout(_filled('A Very Long Road Trip Through Three Countries', ZineFormat.booklet, 12, Paper.letter));
  final longBody = '${_bodies.join('\n\n')}\n\n${_bodies[0]}';
  for (var p = 2; p < 12; p++) {
    if (text.pages[p - 1].photo == null) text = _setPage(text, p, (pg) => pg.copyWith(textMode: TextMode.full, body: longBody));
  }
  cases.add(GoldenCase('full-text-text-left-booklet-12-letter', text));
  cases.add(GoldenCase('test-sheet-mini-a4', _filled('Night Walks', ZineFormat.mini, 8, Paper.a4), test: true));
  cases.add(GoldenCase('test-sheet-booklet-16-letter', _filled('Field Notes 16', ZineFormat.booklet, 16, Paper.letter), test: true));
  // Cover titles on a label: one line, and a long one in another font and size.
  Zine label(Zine z, [FontId? font]) => _setPage(z, 1, (pg) => pg.copyWith(bleed: true, textStyle: font == null ? null : TextBlockStyle(font: font)));
  cases.add(GoldenCase('label-title-mini-a4', label(_filled('Night Walks', ZineFormat.mini, 8, Paper.a4))));
  cases.add(GoldenCase(
    'label-title-booklet-8-letter',
    label(_filled('A Very Long Road Trip Through Three Countries', ZineFormat.booklet, 8, Paper.letter), FontId.condensed),
  ));
  // One photo across two facing pages: Fit, Fill zoomed and turned, and edge to edge.
  Zine spanning(Zine z) {
    z = _setPage(z, 2, (pg) => pg.copyWith(photo: _photo(1, const PhotoPatch(mode: PhotoMode.fit))));
    z = _setPage(z, 4, (pg) => pg.copyWith(photo: _photo(1, const PhotoPatch(mode: PhotoMode.fill, quarter: 2, fine: 6, zoom: 1.5, panX: 0.1, panY: -0.1))));
    z = _setPage(z, 6, (pg) => pg.copyWith(photo: _photo(0, const PhotoPatch(mode: PhotoMode.fill))));
    for (final p in [2, 4, 6]) {
      z = setSpanSpread(z, p, true);
    }
    return z.withPageBleed(7, true);
  }

  cases.add(GoldenCase(
    'photo-across-mini-a4',
    spanning(_filled('Night Walks', ZineFormat.mini, 8, Paper.a4,
        background: PatternKey.dots,
        bg: (b) => BackgroundOverrides(pattern: b.pattern, spacingMm: b.spacingMm, color: b.color, opacity: b.opacity, photoMat: PhotoMat.plain))),
  ));
  cases.add(GoldenCase('photo-across-booklet-8-letter', spanning(_filled('Field Notes 8', ZineFormat.booklet, 8, Paper.letter))));
  // Several photos on a page (#250): each layout, with Fit, turns and an empty place, which prints as paper.
  Zine layouts(Zine z) {
    for (final (i, layout) in [PhotoLayout.four, PhotoLayout.bigSmall, PhotoLayout.stacked, PhotoLayout.sideBySide].indexed) {
      final p = i + 2;
      z = setPhotoLayout(setPageKind(z, p, PageRole.photo), p, layout);
      z = _setPage(
        z,
        p,
        (pg) => pg.copyWith(photo: _photo(i), items: [for (final (n, it) in pg.items.indexed) n == 2 ? it : it.copyWith(photo: _photo(i + n + 1))]),
      );
    }
    return z;
  }

  cases.add(GoldenCase('photo-layouts-mini-a4', layouts(_filled('Night Walks', ZineFormat.mini, 8, Paper.a4))));
  cases.add(GoldenCase('photo-layouts-booklet-8-letter', layouts(_filled('Field Notes 8', ZineFormat.booklet, 8, Paper.letter))));
  // Every photo look: on the cover, on pages and in an added box.
  Photo looking(int i, LookSettings look, [PhotoPatch extra = const PhotoPatch()]) => _photo(i, extra).copyWith(look: look);
  var looks = _filled('Four Looks', ZineFormat.booklet, 8, Paper.letter);
  looks = _setPage(looks, 1, (pg) => pg.copyWith(photo: looking(0, const LookSettings(look: PhotoLook.bw))));
  looks = _setPage(looks, 2, (pg) => pg.copyWith(photo: looking(1, const LookSettings(look: PhotoLook.halftone))));
  looks = _setPage(looks, 4, (pg) => pg.copyWith(photo: looking(0, const LookSettings(look: PhotoLook.riso, dot: 0.7, inks: 1))));
  looks = _setPage(looks, 6, (pg) => pg.copyWith(photo: looking(1, const LookSettings(look: PhotoLook.grain), const PhotoPatch(mode: PhotoMode.fill))));
  looks = _setPage(
    looks,
    7,
    (pg) => pg.copyWith(textMode: TextMode.blank, items: [
      PageItem(id: 'box', kind: ItemKind.photo, x: 0.1, y: 0.2, w: 0.8, h: 0.5, photo: looking(0, const LookSettings(look: PhotoLook.riso, dot: 0))),
    ]),
  );
  cases.add(GoldenCase('photo-looks-booklet-8-letter', looks));
  // Every sticker, in its own colour and in another one, and every drawing tool.
  List<Sticker> rows(List<String> kinds, int cols, double w, double h, [String? color]) => [
        for (final (i, kind) in kinds.indexed)
          Sticker(
            id: kind,
            kind: kind,
            x: 0.05 + ((i % cols) * 0.9) / cols,
            y: 0.05 + (i ~/ cols) * (h + 0.03),
            w: w,
            h: h,
            rotation: (i * 17) % 40,
            color: color,
          ),
      ];
  List<double> wave(double dy) => [for (var i = 0; i < 24; i++) i.isOdd ? dy + 0.05 * math.sin(i / 2) : 0.1 + i * 0.035];
  final signs = [...stickerKinds[StickerGroup.stamps]!, ...stickerKinds[StickerGroup.shapes]!];
  var decor = _filled('Cut and Paste', ZineFormat.mini, 8, Paper.a4);
  decor = _setPage(decor, 2, (pg) => pg.copyWith(stickers: rows(stickerKinds[StickerGroup.tape]!, 2, 0.4, 0.08)));
  decor = _setPage(decor, 3, (pg) => pg.copyWith(textMode: TextMode.blank, stickers: rows(signs, 3, 0.26, 0.18)));
  decor = _setPage(decor, 4, (pg) => pg.copyWith(stickers: rows([...signs, 'tape-pink'], 4, 0.2, 0.14, '#0b4a3e')));
  decor = _setPage(decor, 5, (pg) => pg.copyWith(textMode: TextMode.blank, stickers: rows(stickerKinds[StickerGroup.letters]!, 6, 0.12, 0.09)));
  decor = _setPage(
    decor,
    6,
    (pg) => pg.copyWith(drawing: [
      Stroke(tool: StrokeTool.marker, color: '#f7e65a', width: 0.05, points: wave(0.3)),
      Stroke(tool: StrokeTool.pen, color: '#b3134f', width: 0.016, points: wave(0.45)),
      Stroke(tool: StrokeTool.pencil, color: '#141614', width: 0.016, points: wave(0.6)),
      const Stroke(tool: StrokeTool.pen, color: '#1f4fb8', width: 0.05, points: [0.5, 0.8]),
    ]),
  );
  cases.add(GoldenCase('stickers-drawing-mini-a4', decor));
  // Black lettering straight on a full-page cover photo (#249), solid and hollow.
  Zine black(Zine z, TitleStyle style) =>
      _setPage(z, 1, (pg) => pg.copyWith(bleed: true)).copyWith(titleStyle: style).withTitleInk(TitleInk.black, fixed: false);
  cases.add(GoldenCase('black-title-mini-a4', black(_filled('Night Walks', ZineFormat.mini, 8, Paper.a4), TitleStyle.white)));
  cases.add(GoldenCase('black-title-booklet-8-letter', black(_filled('Field Notes 8', ZineFormat.booklet, 8, Paper.letter), TitleStyle.outline)));
  return cases;
}
