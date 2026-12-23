import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/sample_zines.dart';
import 'package:zinemaker/data/services/starters.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/platform/render/render.dart' show pageTextLayout;

Zine _blank([int pages = 8, ZineFormat format = ZineFormat.mini]) =>
    createZine(CreateZineOptions(format: format, pageCount: pages, paper: Paper.a4, name: 'Mine'));

void main() {
  test('every drawing a starter, a sample or Staple uses is bundled', () {
    final ids = {...borrowedPhotos, for (final s in starters) ...imageIdsOf(startWith(_blank(), s)), for (final s in samples) ...imageIdsOf(sampleZine(s))};
    for (final id in ids) {
      expect(id, startsWith(artPrefix));
      expect(File('assets/art/${id.substring(artPrefix.length)}.webp').existsSync(), isTrue, reason: id);
    }
    expect(Directory('assets/art').listSync(), hasLength(ids.length), reason: 'no unused drawings');
  });

  for (final s in starters) {
    test('${s.name} fits every page count and paper', () {
      for (final pages in formats[ZineFormat.booklet]!.pageCounts) {
        for (final paper in Paper.values) {
          final z = startWith(_blank(pages, ZineFormat.booklet), s).copyWith(paper: paper);
          expect(z.pages, hasLength(pages));
          expect(z.pages.first.title, 'Mine');
          for (var p = 1; p <= pages; p++) {
            expect(pageTextLayout(z, p)?.fits ?? true, isTrue, reason: '${paper.key} page $p of $pages');
          }
        }
      }
    });
  }

  for (final s in samples) {
    test('the sample ${s.name} fits, its title on a label over a full-page cover', () {
      final z = sampleZine(s);
      expect(formats[s.format]!.pageCounts, contains(z.pageCount));
      for (var p = 1; p <= z.pageCount; p++) {
        expect(pageTextLayout(z, p)?.fits ?? true, isTrue, reason: 'page $p');
        expect(pageRole(z, p), p == 1 ? PageRole.cover : (z.pages[p - 1].kind ?? PageRole.back));
      }
      expect(pageTextLayout(z, 1)!.label, z.pageFullBleed(1) ? isNotNull : isNull);
    });
  }

  test('new zines get a label; zines without a choice keep the outline', () {
    final z = _blank().withFullBleed(true);
    final label = pageTextLayout(z, 1)!.label!;
    final size = zinePageSize(z);
    expect(label.x + label.w, lessThan(size.widthMm));
    expect(label.y, greaterThan(size.heightMm * 0.6));
    expect(label.y + label.h, lessThan(size.heightMm));
    expect(z.withFullBleed(false).withFullBleed(true).titleStyle, TitleStyle.label);
    final old = Zine.fromJson(z.toJson()..remove('titleStyle'));
    expect(old.titleStyleOrDefault, TitleStyle.outline);
    expect(pageTextLayout(old, 1)!.label, isNull);
  });

  group('a draft from photos', () {
    List<String> ids(int n) => [for (var i = 1; i <= n; i++) 'i$i'];

    test('one photo a page, the first on the cover, the eighth on the back', () {
      final z = draftFromPhotos(_blank(), ids(8));
      expect([for (final p in z.pages) p.photo?.imageId], ids(8));
      expect(pageRole(z, 8), PageRole.photo);
      expect(z.isFullBleed, isTrue);
    });

    test('fewer photos leave photo pages to fill and a line on the back', () {
      final z = draftFromPhotos(_blank(), ids(3), fullPage: false);
      expect([for (var p = 2; p < 8; p++) pageRole(z, p)], everyElement(PageRole.photo));
      expect(z.pages[3].photo, isNull);
      expect(z.pages.last.backText, 'Your turn.');
      expect(z.isFullBleed, isFalse);
    });

    test('caption boxes come and go with the choice of words', () {
      final z = draftFromPhotos(_blank(), ids(4));
      int boxes(Zine z) => z.pages.fold(0, (n, p) => n + p.items.length);
      expect(boxes(z), 3); // not on the cover
      expect(boxes(withDraftWords(z, DraftWords.title)), 0);
      expect(withDraftWords(z, DraftWords.none).titleStyleOrDefault, TitleStyle.none);
      expect(boxes(withDraftWords(withDraftWords(z, DraftWords.none), DraftWords.captions)), 3);
    });
  });
}
