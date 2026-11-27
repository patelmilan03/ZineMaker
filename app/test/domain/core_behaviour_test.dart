// Dart port of the demo's behaviour tests (web/test/core/*.test.ts, minus
// fold motion, which stays web-only per D4c).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/imposition.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/core/textfit.dart';

String fmt(Side s) => s.cells.map((c) => c.page).join('|');

void main() {
  group('mini-zine imposition', () {
    final mini = impose(ZineFormat.mini, 8, Paper.a4);
    final side = mini.sides.single;

    test('top row is 5,4,3,2 rotated 180°, bottom row is 6,7,8,1 upright', () {
      final top = side.cells.where((c) => c.yMm == 0).toList()..sort((a, b) => a.xMm.compareTo(b.xMm));
      final bot = side.cells.where((c) => c.yMm > 0).toList()..sort((a, b) => a.xMm.compareTo(b.xMm));
      expect(top.map((c) => c.page), [5, 4, 3, 2]);
      expect(top.every((c) => c.rotation == 180), isTrue);
      expect(bot.map((c) => c.page), [6, 7, 8, 1]);
      expect(bot.every((c) => c.rotation == 0), isTrue);
    });

    test('cut line runs across the middle two columns on the centre line', () {
      final cut = side.marks.single;
      expect([cut.x1Mm, cut.x2Mm, cut.y1Mm, cut.y2Mm], [297 / 4, 297 * 3 / 4, 105, 105]);
    });

    test('A4 mini page is 74.25 × 105 mm', () {
      expect(mini.pageWidthMm, 74.25);
      expect(mini.pageHeightMm, 105);
    });
  });

  group('booklet imposition', () {
    test('N=8 matches the brief, flip on short edge', () {
      final b8 = impose(ZineFormat.booklet, 8, Paper.a4);
      expect(b8.sides.map(fmt), ['8|1', '2|7', '6|3', '4|5']);
      expect(b8.duplex, Duplex.shortEdge);
    });

    test('every page appears exactly once and leaves line up, N = 4..40', () {
      for (var n = 4; n <= 40; n += 4) {
        final imp = impose(ZineFormat.booklet, n, Paper.letter);
        final pages = imp.sides.expand((s) => s.cells.map((c) => c.page)).toList()..sort();
        expect(pages, List.generate(n, (i) => i + 1), reason: 'n=$n');
        expect(imp.sides.length, n ~/ 2);
        for (var i = 0; i < n ~/ 4; i++) {
          final f = imp.sides[2 * i];
          final b = imp.sides[2 * i + 1];
          expect(b.cells[0].page, f.cells[1].page + 1);
          expect(b.cells[1].page, f.cells[0].page - 1);
        }
      }
    });

    test('N=16 sheet order', () {
      expect(impose(ZineFormat.booklet, 16, Paper.a4).sides.map(fmt),
          ['16|1', '2|15', '14|3', '4|13', '12|5', '6|11', '10|7', '8|9']);
    });

    test('Letter booklet page is 139.7 × 215.9 mm', () {
      final s = pageSize(ZineFormat.booklet, Paper.letter);
      expect([s.widthMm, s.heightMm], [139.7, 215.9]);
    });

    test('rejects invalid page counts, formats and papers', () {
      expect(() => impose(ZineFormat.booklet, 10, Paper.a4), throwsArgumentError);
      expect(() => impose(ZineFormat.mini, 12, Paper.a4), throwsArgumentError);
      expect(() => Paper.parse('tabloid'), throwsArgumentError);
      expect(() => parsePageCount(8.5), throwsArgumentError);
    });

    test('reading spreads and leaves', () {
      expect(readingSpreads(8), [
        [1],
        [2, 3],
        [4, 5],
        [6, 7],
        [8],
      ]);
      expect(leaves(8).map((l) => [l.front, l.back]), [
        [1, 2],
        [3, 4],
        [5, 6],
        [7, 8],
      ]);
    });
  });

  group('photo maths', () {
    const slot = Box(x: 0, y: 0, w: 100, h: 150);

    test('fill covers the slot and pan is clamped', () {
      final r = resolvePhoto(slot, const PhotoInput(mode: PhotoMode.fill, zoom: 1, quarter: 0, fine: 0, panX: 5, panY: 0), 3000, 4000);
      expect((r.scale - math.max(100 / 3000, 150 / 4000)).abs(), lessThan(1e-9));
      expect((r.cx - 50 - 6.25).abs(), lessThan(1e-6));
    });

    test('rotated fill still covers every slot corner', () {
      for (final fine in [-45.0, -20.0, 7.0, 33.0, 45.0]) {
        final q = resolvePhoto(slot, PhotoInput(mode: PhotoMode.fill, zoom: 1, quarter: 1, fine: fine, panX: 1, panY: -1), 3000, 4000);
        for (final (x, y) in [(0.0, 0.0), (100.0, 0.0), (0.0, 150.0), (100.0, 150.0)]) {
          final dx = x - q.cx;
          final dy = y - q.cy;
          final c = math.cos(-q.angle);
          final s = math.sin(-q.angle);
          final ix = dx * c - dy * s;
          final iy = dx * s + dy * c;
          expect(ix.abs() <= 3000 * q.scale / 2 + 1e-6 && iy.abs() <= 4000 * q.scale / 2 + 1e-6, isTrue,
              reason: 'corner out fine=$fine');
        }
      }
    });

    test('fit at zoom 1 is centred and has a DPI', () {
      final f = resolvePhoto(slot, const PhotoInput(mode: PhotoMode.fit, zoom: 1, quarter: 0, fine: 0, panX: 0.3, panY: 0.3), 3000, 4000);
      expect(f.panX, 0);
      expect(f.dpi, greaterThan(0));
    });

    test('DPI status thresholds', () {
      expect(dpiStatus(310), DpiStatus.ok);
      expect(dpiStatus(200), DpiStatus.warn);
      expect(dpiStatus(100), DpiStatus.low);
    });
  });

  group('text fit', () {
    double mono(String t) => t.length * 0.6;

    test('wraps words to the line width', () {
      expect(wrapText('aaa bbb ccc', 4.8, mono), ['aaa bbb', 'ccc']);
    });

    test('600 characters fit a mini-zine text page on A4 and Letter', () {
      final longText = List.filled(120, 'word').join(' ');
      for (final paper in [Paper.a4, Paper.letter]) {
        final ps = pageSize(ZineFormat.mini, paper);
        final box = pageBoxes(PageRole.text, ps.widthMm, ps.heightMm).full!;
        final rng = fullTextRangePt(ps.widthMm);
        final fit = fitText(longText, box, rng.min, rng.max, 1.35, mono);
        expect(fit.fits, isTrue, reason: '600 chars must fit mini $paper: ${fit.sizePt}');
      }
    });

    test('Courier Prime measure is 1228/2048 em per code point', () {
      expect(courierMeasureEm('abc'), 3 * 1228 / 2048);
      expect(courierMeasureEm(''), 0);
      expect(courierMeasureEm('a\u{1F600}'), 2 * 1228 / 2048);
    });
  });

  group('model', () {
    test('page roles and swap layout', () {
      final z = createZine(const CreateZineOptions(format: ZineFormat.booklet, pageCount: 8, paper: Paper.a4, name: 'Test'));
      expect([for (var p = 1; p <= 8; p++) pageRole(z, p)], [
        PageRole.cover,
        PageRole.photo,
        PageRole.text,
        PageRole.photo,
        PageRole.text,
        PageRole.photo,
        PageRole.text,
        PageRole.back,
      ]);
      final edited = z.copyWith(pages: [
        for (var i = 0; i < 8; i++) i == 1 ? z.pages[i].copyWith(caption: 'left') : i == 2 ? z.pages[i].copyWith(caption: 'right') : z.pages[i],
      ]);
      final sw = swapLayout(edited);
      expect([pageRole(sw, 2), pageRole(sw, 3)], [PageRole.text, PageRole.photo]);
      expect(sw.pages[1].caption, 'right');
    });

    test('clock and id can be injected (D11g)', () {
      final z = createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4, name: 'X'),
          ModelDeps(now: () => 1000, newId: () => 'zfixed'));
      expect([z.id, z.createdAt, z.updatedAt], ['zfixed', 1000, 1000]);
      final d = duplicateZine(z, const {}, ModelDeps(now: () => 2000, newId: () => 'zcopy'));
      expect([d.id, d.createdAt, d.name, d.nameLinked], ['zcopy', 2000, 'X copy', false]);
    });

    test('backgrounds: zine default + page override', () {
      var z = createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4, name: 'BG', background: PatternKey.squares));
      expect(pageBackground(z, 3).pattern, PatternKey.squares);
      Zine setBg(Zine z, int index, PageBackground bg) =>
          z.copyWith(pages: [for (var i = 0; i < z.pages.length; i++) i == index ? z.pages[i].copyWith(background: bg) : z.pages[i]]);
      z = setBg(z, 2, PageBackground.dots);
      expect(pageBackground(z, 3).pattern, PatternKey.dots);
      z = setBg(z, 3, PageBackground.none);
      expect(pageBackground(z, 4).pattern, PatternKey.none);
      expect(pageBackground(z, 5).spacingMm, background.defaults.spacingMm);
      expect(hasPageOverrides(z), isTrue);
      final old = z.copyWith(clearBackground: true); // zine saved before backgrounds existed
      expect(pageBackground(old, 1).pattern, PatternKey.none);
    });
  });

  group('tiers', () {
    test('background features (from the demo test)', () {
      expect(isAllowed('background.squares', false), isTrue);
      expect(isAllowed('background.dots', false), isFalse);
      expect(isAllowed('background.spacing', true), isTrue);
    });

    test('M1 changes: swap free; unlimited zines and exports are Pro', () {
      expect(tiers['layout.swap'], Tier.free);
      expect(isProFeature('zines.unlimited'), isTrue);
      expect(isProFeature('exports.unlimited'), isTrue);
      expect(freeZineLimit, 3);
      expect(freeExportsPerMonth, 20);
    });

    test('unknown features stay locked, even for Pro', () {
      expect(isAllowed('no.such.feature', true), isFalse);
      expect(isProFeature('no.such.feature'), isFalse);
    });
  });
}
