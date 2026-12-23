// The three sample zines a first visit sees, the same as the web's
// (web/src/app/samples.ts). Their pictures are drawings in assets/art, stored
// exactly like user photos.

import 'dart:ui' as ui;

import '../../domain/core/config.dart';
import '../../domain/core/items.dart';
import '../../domain/core/layout.dart' show PageRole;
import '../../domain/core/model.dart';
import '../../domain/core/rich_text.dart';
import '../../platform/images/images.dart';
import '../../platform/images/photo_import.dart';
import '../repositories/zine_repository.dart';
import 'starters.dart' show artBytes, artPrefix;

class Sample {
  const Sample(this.name, this.format, this.pages, {this.background, this.photos = false});
  final String name;
  final ZineFormat format;
  final BackgroundOverrides? background;

  /// Photos fill every page.
  final bool photos;

  /// The pages, their photos named after the drawing.
  final List<Page> pages;
}

Page _cover(String art, FontId font, {bool? bleed}) =>
    newPage().copyWith(photo: newPhoto('$artPrefix$art'), textStyle: TextBlockStyle(font: font), bleed: bleed);

/// A drawing with a line of words over its upper edge, or edge to edge without.
Page _photo(String art, [String line = '', FontId font = FontId.mono]) {
  final page = newPage().copyWith(kind: PageRole.photo, photo: newPhoto('$artPrefix$art'));
  if (line.isEmpty) return page.copyWith(bleed: true);
  return page.copyWith(items: [
    PageItem(id: 'line-$art', kind: ItemKind.text, x: 0.12, y: 0.07, w: 0.76, h: 0.07, text: line, font: font, align: BlockAlign.left, color: ItemColor.white),
  ]);
}

Page _words(String body, FontId font, TextSize size, [Mark Function(int start, int end)? mark, String part = '']) => newPage().copyWith(
      kind: PageRole.text,
      textMode: TextMode.full,
      body: body,
      textSize: size,
      textStyle: TextBlockStyle(font: font, marks: {
        if (mark != null) TextPart.body: [mark(body.indexOf(part), body.indexOf(part) + part.length)],
      }),
    );

Page _last(String text, FontId font) => newPage().copyWith(backMode: BackMode.text, backText: text, textStyle: TextBlockStyle(font: font));

final samples = <Sample>[
  Sample('Night Walks', ZineFormat.booklet, [
    _cover('night.lamp.3', FontId.condensed, bleed: true),
    _words(
      'After eleven the street belongs to dogs, watchmen and whoever cannot sleep.\n\nI took the long way home for twelve nights and photographed what was still lit.',
      FontId.mono,
      TextSize.small,
      (a, b) => Mark(a, b, italic: true),
      'whoever cannot sleep',
    ),
    _photo('night.windows.8', 'Block C, 11:20 pm'),
    _photo('night.road.5'),
    _words('Rain at ten.\nEverything doubled.', FontId.mono, TextSize.large, (a, b) => Mark(a, b, bold: true), 'Rain at ten.'),
    _photo('night.lane.2'),
    _photo('night.shutter.4', 'The key shop, shut since nine'),
    _photo('night.moon.6'),
    _words('A power cut, four minutes long. Someone on a roof started singing and nobody told them to stop.', FontId.mono, TextSize.medium),
    _photo('night.windows.21', 'Block C, 1:05 am'),
    _photo('night.road.14'),
    _last('Walk home slowly.', FontId.mono),
  ]),
  Sample('Soft Geometry', ZineFormat.mini, photos: true, [
    _cover('soft.0', FontId.serif),
    for (var n = 1; n <= 7; n++) newPage().copyWith(kind: PageRole.photo, photo: newPhoto('${artPrefix}soft.$n')),
  ]),
  Sample('Field Notes', ZineFormat.mini, background: const BackgroundOverrides(pattern: PatternKey.dots, spacingMm: 4, color: InkKey.blue, opacity: 0.35, photoMat: PhotoMat.grid), [
    _cover('field.0', FontId.hand),
    _words('Monday. Fern, from behind the water tank. Pressed it in a phone bill overnight.', FontId.hand, TextSize.medium, (a, b) => Mark(a, b, bold: true), 'Monday.'),
    _photo('field.1', 'Curry leaf, terrace pot', FontId.hand),
    _photo('field.2', 'Wild carrot, railway side', FontId.hand),
    _words('Leave the leaf in the sun for eleven minutes. Ten is pale. Twelve is mud.', FontId.hand, TextSize.medium, (a, b) => Mark(a, b, underline: true), 'eleven minutes'),
    _photo('field.3', 'Grass, no name yet', FontId.hand),
    _photo('field.4', 'Sunflower, borrowed', FontId.hand),
    _last('Rinse in cold water. Dry flat.', FontId.hand),
  ]),
];

/// The sample names, in library order.
final sampleNames = [for (final s in samples) s.name];

/// A sample before its drawings are stored.
Zine sampleZine(Sample s, [ModelDeps deps = const ModelDeps()]) {
  final base = createZine(CreateZineOptions(format: s.format, pageCount: s.pages.length, paper: Paper.a4, name: s.name), deps);
  return Zine(
    id: base.id,
    name: base.name,
    nameLinked: base.nameLinked,
    format: base.format,
    pageCount: base.pageCount,
    paper: base.paper,
    layout: base.layout,
    background: s.background ?? base.background,
    pages: [s.pages.first.copyWith(title: s.name), ...s.pages.skip(1)],
    createdAt: base.createdAt,
    updatedAt: base.updatedAt,
    sample: true,
    fullBleed: s.photos ? true : null,
    titleStyle: base.titleStyle,
  );
}

/// The drawing as a photo. Booklet pages are twice as wide, so their pictures
/// need more pixels to print sharp.
Future<ui.Image> _drawing(String id, double by) async {
  final codec = await ui.instantiateImageCodec(await artBytes(id));
  final art = (await codec.getNextFrame()).image;
  codec.dispose();
  if (by == 1) return art;
  final w = (art.width * by).round(), h = (art.height * by).round();
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawImageRect(
    art,
    ui.Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  final picture = recorder.endRecording();
  final out = await picture.toImage(w, h);
  picture.dispose();
  art.dispose();
  return out;
}

/// Builds and stores the sample zines; returns them in library order.
Future<List<Zine>> seedSamples({
  required ZineRepository repo,
  required ImageStore images,
  required PhotoImporter importer,
  int Function()? now,
  void Function(double fraction)? onProgress,
  Set<String>? only,
}) async {
  final clock = now ?? () => DateTime.now().millisecondsSinceEpoch;
  final wanted = [for (final s in samples) if (only == null || only.contains(s.name)) s];
  final total = wanted.fold(0, (n, s) => n + s.pages.where((p) => p.photo != null).length);
  var step = 0;
  final out = <Zine>[];
  for (final s in wanted) {
    final created = clock() - (samples.length - samples.indexOf(s)) * 60000;
    final draft = sampleZine(s, ModelDeps(now: () => created));
    final stored = <String, String>{};
    for (final id in imageIdsOf(draft)) {
      final art = await _drawing(id, s.format == ZineFormat.booklet ? 1.8 : 1);
      final rec = await importer.importImage(art, draft.id);
      art.dispose();
      await images.putImage(rec);
      stored[id] = rec.id;
      onProgress?.call(++step / total);
    }
    final zine = draft.copyWith(pages: [for (final p in draft.pages) renamePhotos(p, stored)]);
    await repo.put(zine);
    out.add(zine);
  }
  return out;
}
