// Ready-made starts for a new zine: the three starters (the same as the web's
// web/src/art/zines.ts) and a draft made from a pile of photos. The starters'
// pictures are drawings in assets/art; until keepArt() stores them they are
// photos named "art:<drawing>".

import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;

import '../../domain/core/config.dart';
import '../../domain/core/items.dart';
import '../../domain/core/layout.dart' show PageRole;
import '../../domain/core/model.dart';
import '../../domain/core/rich_text.dart';
import '../../platform/images/images.dart';
import '../../platform/images/photo_import.dart';

const artPrefix = 'art:';

/// Every drawing is this size.
const artWidth = 1000, artHeight = 1414;

Future<Uint8List> artBytes(String imageId) async {
  final data = await rootBundle.load('assets/art/${imageId.substring(artPrefix.length)}.webp');
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// The photos Staple lends to someone who has none at hand.
const borrowedPhotos = [
  'art:street.auto.pink',
  'art:street.chai.lemon',
  'art:street.crow.sky',
  'art:street.umbrella.tang',
  'art:street.chappal.pink',
  'art:street.kite.sky',
  'art:street.cat.lemon',
];

const _borrowedWords = {
  'art:street.chai.lemon': '4:10 pm, first chai.',
  'art:street.crow.sky': 'He owns this wire.',
  'art:street.umbrella.tang': 'July, all of it.',
  'art:street.chappal.pink': 'Outside the temple. Whose?',
  'art:street.kite.sky': 'Lost, 14 January.',
  'art:street.cat.lemon': 'Not her cushion.',
};

class Starter {
  const Starter({required this.id, required this.name, required this.about, required this.title, required this.photos, required this.pages});

  final String id;
  final String name;
  final String about;

  /// The title used when the person leaves theirs empty.
  final String title;

  /// Photos fill every page.
  final bool photos;
  final List<Page> Function() pages;
}

Page _picture(String name, {bool? bleed}) => newPage().copyWith(kind: PageRole.photo, photo: newPhoto('$artPrefix$name'), bleed: bleed);

Page _words(String body, FontId font, {int bold = 0}) => newPage().copyWith(
      kind: PageRole.text,
      textMode: TextMode.full,
      body: body,
      textSize: TextSize.large,
      textStyle: TextBlockStyle(font: font, marks: bold == 0 ? const {} : {TextPart.body: [Mark(0, bold, bold: true)]}),
    );

Page _cover(String name, FontId font) =>
    newPage().copyWith(photo: newPhoto('$artPrefix$name'), textStyle: TextBlockStyle(font: font), bleed: true);

Page _last(String text, FontId font) => newPage().copyWith(backMode: BackMode.text, backText: text, textStyle: TextBlockStyle(font: font));

final starters = <Starter>[
  Starter(
    id: 'travel',
    name: 'Travel journal',
    about: 'One stop per page, a photo and a line.',
    title: 'Three Days Away',
    photos: false,
    pages: () => [
      _cover('field.3', FontId.hand),
      _words('Day one. Where I got off, and the first thing I noticed.', FontId.hand, bold: 8),
      _picture('night.road.5'),
      _picture('field.2'),
      _words('Day two. What I ate, who I met, what it cost.', FontId.hand, bold: 8),
      _picture('night.lane.2'),
      _words('Day three. What I would go back for.', FontId.hand, bold: 10),
      _last('Ticket stub goes here.', FontId.hand),
    ],
  ),
  Starter(
    id: 'photo',
    name: 'Photo essay',
    about: 'Full pages, hardly any words.',
    title: 'After Dark',
    photos: true,
    pages: () => [
      _cover('night.moon.6', FontId.condensed),
      for (final n in const ['windows.8', 'lamp.3', 'road.14', 'shutter.4', 'lane.2', 'windows.21', 'road.5']) _picture('night.$n'),
    ],
  ),
  Starter(
    id: 'poetry',
    name: 'Poetry zine',
    about: 'One poem per page, plenty of room.',
    title: 'Small Hours',
    photos: false,
    pages: () => [
      _cover('soft.7', FontId.serif),
      _words('First poem\n\nWrite the short one here.\nLet it end early.', FontId.serif, bold: 10),
      _words('Second poem\n\nLeave a line empty\n\nwhen you want a breath.', FontId.serif, bold: 11),
      _picture('soft.3', bleed: true),
      _words('Third poem\n\nThis page faces a picture.\nIt can be quieter.', FontId.serif, bold: 10),
      _words('Last poem\n\nThe one you would read aloud.', FontId.serif, bold: 9),
      _picture('soft.5'),
      _last('Read it to someone.', FontId.serif),
    ],
  ),
];

/// Fills a new zine from a starter. Longer zines get empty pages before the
/// back cover; shorter ones keep the cover, the first pages and the back.
Zine startWith(Zine zine, Starter starter) {
  final pages = starter.pages();
  final inner = pages.sublist(1, pages.length - 1).take(zine.pageCount - 2).toList();
  while (inner.length < zine.pageCount - 2) {
    inner.add(newPage());
  }
  final filled = zine.copyWith(pages: [pages.first.copyWith(title: zine.pages.first.title), ...inner, pages.last]);
  return starter.photos ? filled.copyWith(fullBleed: true) : filled;
}

/// Stores the drawings a zine uses as photos of its own, so they can be
/// changed and deleted like any other photo.
Future<Zine> keepArt(Zine zine, {required ImageStore images, required PhotoImporter importer}) async {
  final stored = <String, String>{};
  for (final id in imageIdsOf(zine).where((id) => id.startsWith(artPrefix))) {
    final rec = await importer.importBytes(await artBytes(id), zine.id);
    await images.putImage(rec);
    stored[id] = rec.id;
  }
  return zine.copyWith(pages: [for (final p in zine.pages) renamePhotos(p, stored)]);
}

enum DraftWords {
  captions('Caption boxes'),
  title('Title only'),
  none('No words');

  const DraftWords(this.label);
  final String label;
}

/// A finished mini-zine from up to 8 photos: the first is the cover, then one
/// a page, and the eighth fills the back cover.
Zine draftFromPhotos(Zine base, List<String> photos, {DraftWords words = DraftWords.captions, bool fullPage = true}) {
  final last = base.pageCount;
  final pages = <Page>[];
  for (var p = 1; p <= last; p++) {
    final id = p <= photos.length ? photos[p - 1] : null;
    final page = base.pages[p - 1].copyWith(photo: id == null ? null : newPhoto(id));
    pages.add(p == 1
        ? page.copyWith(textStyle: const TextBlockStyle(font: FontId.condensed))
        : p == last
            ? (id == null ? page.copyWith(backMode: BackMode.text, backText: 'Your turn.') : page.copyWith(kind: PageRole.photo))
            : page.copyWith(kind: PageRole.photo));
  }
  return withDraftWords(base.copyWith(pages: pages).withFullBleed(fullPage), words);
}

const _captionId = 'draft-caption-';

/// Adds or takes away the caption boxes and the title of a draft. An empty
/// box shows where to write and never prints.
Zine withDraftWords(Zine zine, DraftWords words) => zine.copyWith(
      titleStyle: words == DraftWords.none ? TitleStyle.none : TitleStyle.white,
      pages: [
        for (final (i, page) in zine.pages.indexed)
          page.copyWith(items: [
            for (final it in page.items)
              if (!it.id.startsWith(_captionId)) it,
            if (words == DraftWords.captions && i > 0 && i < zine.pageCount - 1 && page.photo != null)
              _captionBox(page.photo!.imageId),
          ]),
      ],
    );

/// Staple's photos are bright, with room for black words at the top. A photo
/// of one's own gets a white line at the bottom.
PageItem _captionBox(String photo) {
  final words = _borrowedWords[photo];
  return PageItem(
    id: '$_captionId$photo',
    kind: ItemKind.text,
    x: 0.08,
    y: words == null ? 0.8 : 0.05,
    w: 0.84,
    h: words == null ? 0.14 : 0.2,
    text: words ?? '',
    font: FontId.hand,
    color: words == null ? ItemColor.white : ItemColor.ink,
    size: TextSize.large,
  );
}
