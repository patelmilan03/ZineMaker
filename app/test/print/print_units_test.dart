// Pure parts of the print pipeline; same cases as web/test/print/units.test.ts.
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/print/print_units.dart';

void main() {
  group('image sizing', () {
    test('previews fit a 1600 px long edge and never upscale', () {
      expect(previewSize(4000, 3000), (pw: 1600, ph: 1200));
      expect(previewSize(1200, 1600), (pw: 1200, ph: 1600));
      expect(previewSize(800, 600), (pw: 800, ph: 600));
    });

    test('print decode size covers the slot with 5% headroom, capped at the original', () {
      expect(printDecodeSize(4000, 3000, 1000, 700), (w: 1050, h: 788));
      expect(printDecodeSize(1200, 1600, 5000, 6000), (w: 1200, h: 1600));
      expect(printDecodeSize(400, 300, 0.2, 0.1), (w: 1, h: 1));
    });
  });

  group('test sheet check line (D14g)', () {
    test('is exactly 5 cm, centred, 12 mm above the bottom edge, on every paper', () {
      for (final (w, h) in [(297.0, 210.0), (279.4, 215.9), (420.0, 297.0), (210.0, 148.0)]) {
        final c = checkLine(w, h);
        expect(c.line.x2Mm - c.line.x1Mm, checkLineMm);
        expect(checkLineMm, 50);
        expect((c.line.x1Mm + c.line.x2Mm) / 2, closeTo(w / 2, 1e-9));
        expect(c.line.y1Mm, h - 12);
        expect(c.line.y2Mm, h - 12);
        expect(c.ticks, hasLength(2));
        expect(c.ticks.map((t) => t.x1Mm), [c.line.x1Mm, c.line.x2Mm]);
        expect(c.caption, '5 cm: if this measures 5 cm, you printed at 100%');
      }
    });

    test('is 141.73 pt long in the PDF', () {
      expect(checkLineMm * ptPerMm, closeTo(141.732, 1e-3));
    });
  });

  test('PDF file names slug the name, add the paper and the test-sheet suffix', () {
    expect(pdfFilename('Night Walks!', Paper.a4, test: false), 'night-walks-a4.pdf');
    expect(pdfFilename('  ', Paper.letter, test: true), 'zine-fold-test-letter.pdf');
    expect(pdfFilename('x' * 50, Paper.a5, test: false), '${'x' * 40}-a5.pdf');
  });
}
