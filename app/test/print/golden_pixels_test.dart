// Pixel comparison with the web's output (D3c, open question F2: committed
// reference images). shared/goldens/<case>/sheet-<n>.png are the web
// pipeline's PDFs rasterised by pdfjs at 150 DPI (`npm run goldens` in web/).
//
// Flutter has no PDF rasteriser, so each sheet is composed here exactly as
// the PDF places it (the structure test in pdf_builder_test.dart checks those
// placements): every page rendered at print DPI by the Flutter renderer,
// photo pages passed through a JPEG encode at quality 92 like the PDF,
// scaled onto the sheet, plus the dashed cut lines. The test sheet's
// Helvetica label and 5 cm line are masked (Flutter can't draw the PDF's
// Helvetica); their placement is checked in pdf_builder_test.dart.
//
// Pixels are compared with a port of pixelmatch 8 (threshold 0.1, anti-aliased
// pixels ignored), the same rule as the web's M3 goldens.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/bench/golden_cases.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/imposition.dart';
import 'package:zinemaker/domain/core/items.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/platform/images/images.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';
import 'package:zinemaker/platform/render/render.dart';

import 'support/pixelmatch.dart';
import 'support/print_env.dart';

const rasterDpi = 150.0;
const pixelThreshold = 0.1;

/// Tolerance (D15). Flutter and Chrome resample photos and anti-alias edges
/// differently, so even a correct sheet differs from the web's by 0.05–1.6%
/// of pixels, mostly along the test photos' 1 px grid lines. A single
/// threshold loose enough for that would miss a 0.1 mm shift (which adds
/// only about 0.45 percentage points on a text-only sheet). So each sheet
/// side has a recorded baseline (golden_pixel_baselines.json) and may not
/// exceed it by more than [baselineMargin], nor ever exceed [maxDiffRatio].
/// After a deliberate change to either renderer, rerun with
/// UPDATE_PIXEL_BASELINES=1 and review the diff of the baselines file.
const baselineMargin = 0.0025;
const maxDiffRatio = 0.02;
const _baselinesPath = 'test/print/golden_pixel_baselines.json';

Future<ui.Image> _decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final img = (await codec.getNextFrame()).image;
  codec.dispose();
  return img;
}

Future<Uint8List> _rgba(ui.Image img) async => (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();

/// Dashed line like the PDF's [4 3] pattern (lengths in px).
void _dashedLine(ui.Canvas canvas, ui.Offset a, ui.Offset b, double on, double off, ui.Paint paint) {
  final len = (b - a).distance;
  final dir = (b - a) / len;
  for (var d = 0.0; d < len; d += on + off) {
    canvas.drawLine(a + dir * d, a + dir * math.min(d + on, len), paint);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late PrintImages images;
  final report = <String>[];
  final update = Platform.environment['UPDATE_PIXEL_BASELINES'] == '1';
  final baselines = update
      ? <String, double>{}
      : (jsonDecode(File(_baselinesPath).readAsStringSync()) as Map<String, dynamic>).map((k, v) => MapEntry(k, (v as num).toDouble()));
  final measured = <String, double>{};

  setUpAll(() async {
    await loadPrintFonts();
    images = PrintImages(await testImageStore());
  });

  tearDownAll(() {
    if (update) {
      final sorted = Map.fromEntries(measured.entries.toList()..sort((a, b) => a.key.compareTo(b.key)));
      File(_baselinesPath).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(sorted)}\n');
    }
    // Per-sheet ratios, for review.
    File('build/golden_pixels_report.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('${report.join('\n')}\n');
  });

  for (final c in goldenCases()) {
    test('pixels match the web: ${c.name}', () async {
      final zine = c.zine;
      final plan = impose(zine.format, zine.pageCount, zine.paper);
      final dpi = c.test ? printSettings.testSheetDpi : printSettings.dpi;
      final k = dpi / 25.4;
      const sk = rasterDpi / 25.4; // sheet px per mm
      final sheetPx = ((plan.sheetWidthMm * ptPerMm * rasterDpi / 72).round(), (plan.sheetHeightMm * ptPerMm * rasterDpi / 72).round());

      final rotation = {for (final s in plan.sides) for (final cell in s.cells) cell.page: cell.rotation};
      final pages = <int, ui.Image>{};
      for (var p = 1; p <= zine.pageCount; p++) {
        final page = zine.pages[p - 1];
        final wanted = c.test
            ? const <(Box, Photo)>[]
            : [
                if (page.photo != null) (boxesOf(zine, p).photo!, page.photo!),
                for (final it in page.items)
                  if (it.photo != null) (contentBox(it, plan.pageWidthMm, plan.pageHeightMm), it.photo!),
              ];
        final sources = <String, ImageSource>{};
        for (final (slot, photo) in wanted) {
          final info = (await images.imageInfo(photo.imageId))!;
          final r = resolvePhoto(slot, photo, info.w.toDouble(), info.h.toDouble());
          sources[photo.pictureKey] = (await images.loadPhoto(photo, info.w * r.scale * k, info.h * r.scale * k))!;
        }
        final rendered = await renderPageToImage(zine, p, plan.pageWidthMm * k,
            target: RenderTarget.print, getImage: (key) => sources[key], test: c.test, rotate180: rotation[p] == 180);
        for (final src in sources.values) {
          src.img.dispose();
        }
        if (sources.isNotEmpty) {
          // Same JPEG round trip as the PDF's photo pages.
          final jpeg = DartJpegEncoder.encodeSync(await _rgba(rendered.image), rendered.image.width, rendered.image.height, quality: 92);
          pages[p] = await _decode(jpeg.bytes);
          rendered.image.dispose();
        } else {
          pages[p] = rendered.image;
        }
      }

      for (var s = 0; s < plan.sides.length; s++) {
        final side = plan.sides[s];
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        canvas.drawRect(ui.Rect.fromLTWH(0, 0, sheetPx.$1.toDouble(), sheetPx.$2.toDouble()), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
        for (final cell in side.cells) {
          final img = pages[cell.page]!;
          canvas.drawImageRect(
            img,
            ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            ui.Rect.fromLTWH(cell.xMm * sk, cell.yMm * sk, cell.widthMm * sk, cell.heightMm * sk),
            ui.Paint()..filterQuality = ui.FilterQuality.high,
          );
        }
        final cut = printSettings.cutLine;
        final ptPx = rasterDpi / 72;
        final g = (cut.gray * 255).round();
        final cutPaint = ui.Paint()
          ..color = ui.Color.fromARGB(255, g, g, g)
          ..strokeWidth = cut.width * ptPx;
        for (final m in side.marks) {
          _dashedLine(canvas, ui.Offset(m.x1Mm * sk, m.y1Mm * sk), ui.Offset(m.x2Mm * sk, m.y2Mm * sk), cut.dash[0] * ptPx, cut.dash[1] * ptPx, cutPaint);
        }
        final picture = recorder.endRecording();
        final ours = await _rgba(await picture.toImage(sheetPx.$1, sheetPx.$2));
        picture.dispose();

        final ref = await _decode(File('../shared/goldens/${c.name}/sheet-${s + 1}.png').readAsBytesSync());
        expect((ref.width, ref.height), sheetPx, reason: 'sheet ${s + 1} raster size');
        final theirs = await _rgba(ref);

        // Test sheets: mask the Helvetica label and the 5 cm line (bottom 22 mm, centre ±80 mm).
        bool masked(int x, int y) =>
            c.test && y > sheetPx.$2 - 22 * sk && (x - sheetPx.$1 / 2).abs() < 80 * sk;
        final diffMap = Uint8List(ours.length);
        final diff = pixelmatch(ours, theirs, sheetPx.$1, sheetPx.$2, threshold: pixelThreshold, ignore: masked, diff: diffMap);
        final ratio = diff / (sheetPx.$1 * sheetPx.$2);
        final key = '${c.name}/sheet-${s + 1}';
        measured[key] = double.parse(ratio.toStringAsFixed(5));
        report.add('${c.name} sheet ${s + 1}: ${(ratio * 100).toStringAsFixed(3)}%');
        final limit = update ? maxDiffRatio : math.min(maxDiffRatio, (baselines[key] ?? 0) + baselineMargin);
        if (ratio > limit) {
          // Keep the evidence: our sheet and a diff (red = differs).
          final dir = Directory('build/golden_failures/${c.name}')..createSync(recursive: true);
          Future<void> save(Uint8List px, String name) async {
            final c2 = Completer<ui.Image>();
            ui.decodeImageFromPixels(px, sheetPx.$1, sheetPx.$2, ui.PixelFormat.rgba8888, c2.complete);
            final png = await (await c2.future).toByteData(format: ui.ImageByteFormat.png);
            File('${dir.path}/$name').writeAsBytesSync(png!.buffer.asUint8List());
          }

          await save(ours, 'ours-sheet-${s + 1}.png');
          await save(diffMap, 'diff-sheet-${s + 1}.png');
        }
        expect(ratio, lessThanOrEqualTo(limit), reason: '${c.name} sheet ${s + 1}: ${(ratio * 100).toStringAsFixed(3)}% of pixels differ');
      }
      for (final img in pages.values) {
        img.dispose();
      }
    }, timeout: const Timeout(Duration(minutes: 5)));
  }
}
