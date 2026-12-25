// Builds all 15 golden zines (D14e) with the Flutter print pipeline and
// checks each PDF's structure against the imposition, as D3c defines a match:
// sheet count and sizes, page order, and every placed page within ±0.05 mm.
// (The pixel comparison with the web's output waits on open question F2.)
//
// Host tests can't reach the Android encoder, so JPEG pages are encoded with
// the pure-Dart encoder here; the device path is checked on a phone.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/bench/golden_cases.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/imposition.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/print/print_units.dart';
import 'package:zinemaker/platform/images/images.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';
import 'package:zinemaker/platform/pdf/pdf_builder.dart';

import 'support/pdf_reader.dart';
import 'support/print_env.dart';

const _tolMm = 0.05;
const _tolPt = _tolMm * ptPerMm;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PdfBuilder builder;

  setUpAll(() async {
    await loadPrintFonts();
    builder = PdfBuilder(images: PrintImages(await testImageStore()), encoder: const DartJpegEncoder());
  });

  for (final c in goldenCases()) {
    test('golden ${c.name}', () async {
      final zine = c.zine;
      final plan = impose(zine.format, zine.pageCount, zine.paper);
      final labels = <String>[];
      final built = await builder.build(zine, test: c.test, onProgress: (_, label) => labels.add(label));
      final file = PdfFile.parse(built.bytes);

      // Sheets: count and size.
      expect(file.pages, hasLength(plan.sides.length));
      expect(built.sides, plan.sides.length);
      expect(built.sheets, plan.sides.length ~/ (plan.format == ZineFormat.mini ? 1 : 2));
      final sheetW = plan.sheetWidthMm * ptPerMm, sheetH = plan.sheetHeightMm * ptPerMm;

      final dpi = c.test ? printSettings.testSheetDpi : printSettings.dpi;
      final k = dpi / 25.4;
      final pagePx = ((plan.pageWidthMm * k + 0.5).floor(), (plan.pageHeightMm * k + 0.5).floor());

      for (var s = 0; s < plan.sides.length; s++) {
        final side = plan.sides[s];
        final page = file.pages[s];
        expect(page.widthPt, closeTo(sheetW, 1e-3));
        expect(page.heightPt, closeTo(sheetH, 1e-3));

        // Page images: one per cell, in cell order, within ±0.05 mm.
        final placed = page.placements;
        expect(placed, hasLength(side.cells.length));
        for (var i = 0; i < side.cells.length; i++) {
          final cell = side.cells[i];
          final p = placed[i];
          expect(p.x, closeTo(cell.xMm * ptPerMm, _tolPt), reason: 'sheet side $s cell $i x');
          expect(p.y, closeTo(sheetH - (cell.yMm + cell.heightMm) * ptPerMm, _tolPt), reason: 'sheet side $s cell $i y');
          expect(p.w, closeTo(cell.widthMm * ptPerMm, _tolPt));
          expect(p.h, closeTo(cell.heightMm * ptPerMm, _tolPt));
          final img = page.images[p.name]!;
          expect((img.width, img.height), pagePx);
          final onPage = zine.pages[cell.page - 1];
          final hasPhoto = !c.test && (onPage.photo != null || onPage.items.any((it) => it.photo != null));
          expect(img.filter, hasPhoto ? '/DCTDecode' : '/FlateDecode', reason: 'page ${cell.page}');
        }

        // Cut lines: dashed [4 3], 0.6 pt, one per mark.
        expect(RegExp(r'\[4 3\] 0 d').allMatches(page.content), hasLength(side.marks.length));

        // Test sheets: label, the 5 cm line and its two ticks (0.75 pt).
        if (c.test) {
          expect(RegExp(r'(^|\s)0\.75 w').allMatches(page.content), hasLength(3));
          expect(page.content, contains('Tf'));
        } else {
          expect(page.content, isNot(contains('Tf')));
        }
      }

      // 5 cm check line endpoints on test sheets, in points.
      if (c.test) {
        final line = checkLine(plan.sheetWidthMm, plan.sheetHeightMm).line;
        final y = sheetH - line.y1Mm * ptPerMm;
        final m = RegExp(r'([\d.]+) ([\d.]+) m ([\d.]+) ([\d.]+) l').allMatches(file.pages.first.content).where((m) {
          return (double.parse(m[2]!) - y).abs() < 1e-3 && (double.parse(m[4]!) - y).abs() < 1e-3;
        }).toList();
        expect(m, hasLength(1));
        expect(double.parse(m.single[3]!) - double.parse(m.single[1]!), closeTo(checkLineMm * ptPerMm, 1e-3));
      }

      expect(file.info, contains('/Title'));
      expect(labels.first, 'Preparing…');
      expect(labels.last, 'Done');
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('cancelling stops the export', () async {
    final c = goldenCases().first;
    expect(() => builder.build(c.zine, isCancelled: () => true), throwsA(isA<ExportCancelled>()));
  });
}
