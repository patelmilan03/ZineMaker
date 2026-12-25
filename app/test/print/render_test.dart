// The dart:ui page renderer: sizes, the print font, and what lands where.
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/bench/golden_cases.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/imposition.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/core/title_ink.dart';
import 'package:zinemaker/domain/core/rich_text.dart';
import 'package:zinemaker/platform/images/images.dart';
import 'package:zinemaker/platform/render/render.dart';

import 'support/print_env.dart';

Future<({Uint8List rgba, int w, int h})> _pixels(ui.Image img) async {
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  return (rgba: data!.buffer.asUint8List(), w: img.width, h: img.height);
}

List<int> _px(({Uint8List rgba, int w, int h}) p, int x, int y) {
  final i = (y * p.w + x) * 4;
  return p.rgba.sublist(i, i + 3);
}

/// Count of non-white pixels inside a rectangle (px).
int _ink(({Uint8List rgba, int w, int h}) p, int x0, int y0, int x1, int y1) {
  var n = 0;
  for (var y = y0; y < y1; y++) {
    for (var x = x0; x < x1; x++) {
      final i = (y * p.w + x) * 4;
      if (p.rgba[i] < 200 || p.rgba[i + 1] < 200 || p.rgba[i + 2] < 200) n++;
    }
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPrintFonts);

  final zine = goldenCases().firstWhere((c) => c.name == 'booklet-8-a4').zine;
  const k = 150 / 25.4; // 150 DPI keeps the tests quick

  test('the photo behind the title is what decides black or white (#249)', () async {
    Future<ImageSource> photo(int bottom) async {
      final rec = ui.PictureRecorder();
      final c = ui.Canvas(rec);
      c.drawRect(const ui.Rect.fromLTWH(0, 0, 100, 60), ui.Paint()..color = const ui.Color(0xFF808080));
      c.drawRect(const ui.Rect.fromLTWH(0, 60, 100, 82), ui.Paint()..color = ui.Color(bottom));
      return ImageSource(await rec.endRecording().toImage(100, 142), 100, 142);
    }

    final cover = zine.withPageBleed(1, true);
    final snow = await photo(0xFFFFFFFF), night = await photo(0xFF000000);
    expect(inkOn(meanLuminance((await photoUnderTitle(cover, (_) => snow))!)), TitleInk.black);
    expect(inkOn(meanLuminance((await photoUnderTitle(cover, (_) => night))!)), TitleInk.white);
    expect(await photoUnderTitle(cover, (_) => null), isNull);
  });

  test('Courier Prime draws every character 1228/2048 em wide, as textfit assumes', () {
    const sample = 'The quick brown fox, ĀčĘ ŵ!';
    for (final bold in [false, true]) {
      final b = ui.ParagraphBuilder(ui.ParagraphStyle(textDirection: ui.TextDirection.ltr))
        ..pushStyle(ui.TextStyle(fontFamily: 'Courier Prime', fontSize: 100, fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400))
        ..addText(sample);
      final p = b.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
      expect(p.maxIntrinsicWidth, closeTo(sample.runes.length * 100 * typeSettings.advanceEm, 0.01), reason: 'bold: $bold');
    }
  });

  test('each bundled font draws glyphs as wide as its advance table says', () {
    const sample = 'Zines, folded by hand.';
    for (final f in FontId.values) {
      for (final bold in [false, true]) {
        final b = ui.ParagraphBuilder(ui.ParagraphStyle(textDirection: ui.TextDirection.ltr))
          ..pushStyle(ui.TextStyle(
            fontFamily: f.family,
            fontSize: 100,
            fontWeight: (bold ? f.bold : f.regular) == 900 ? ui.FontWeight.w900 : ((bold ? f.bold : f.regular) == 700 ? ui.FontWeight.w700 : ui.FontWeight.w400),
            fontFeatures: const [ui.FontFeature.disable('kern'), ui.FontFeature.disable('liga'), ui.FontFeature.disable('calt')],
          ))
          ..addText(sample);
        final p = b.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
        final em = sample.runes.fold(0.0, (w, cp) => w + fontCharEm(f, bold, cp));
        expect(p.maxIntrinsicWidth, closeTo(em * 100, 0.5), reason: '${f.key} bold: $bold');
      }
    }
  });

  test('right-aligned styled caption puts its ink at the right edge', () async {
    final page = zine.pages[2];
    final styled = page.copyWith(
      caption: 'Short line',
      textStyle: const TextBlockStyle(align: BlockAlign.right, font: FontId.serif, marks: {
        TextPart.caption: [Mark(0, 5, bold: true, italic: true, underline: true)],
      }),
    );
    final z = zine.copyWith(pages: [...zine.pages]..[2] = styled);
    final size = zinePageSize(z);
    final r = await renderPageToImage(z, 3, size.widthMm * k, target: RenderTarget.print);
    final p = await _pixels(r.image);
    final t = r.info.text!;
    expect(t.plain, isFalse);
    final b = t.box;
    final midX = ((b.x + b.w / 2) * k).round();
    final left = _ink(p, (b.x * k).floor(), (b.y * k).floor(), midX, ((b.y + b.h) * k).ceil());
    final right = _ink(p, midX, (b.y * k).floor(), ((b.x + b.w) * k).ceil(), ((b.y + b.h) * k).ceil());
    expect(left, 0);
    expect(right, greaterThan(100));
    r.image.dispose();
  });

  test('pages render at the page size in pixels', () async {
    final size = zinePageSize(zine);
    final r = await renderPageToImage(zine, 2, size.widthMm * k, target: RenderTarget.print);
    expect([r.image.width, r.image.height], [(size.widthMm * k).round(), (size.heightMm * k).round()]);
    r.image.dispose();
  });

  test('a print text page is white paper with ink only inside its text box', () async {
    final size = zinePageSize(zine);
    final r = await renderPageToImage(zine, 3, size.widthMm * k, target: RenderTarget.print);
    final p = await _pixels(r.image);
    expect(_px(p, 2, 2), [255, 255, 255]);
    final t = r.info.text!;
    expect(t.lines, isNotEmpty);
    expect(t.valign, TextVAlign.bottom); // caption page
    final b = t.box;
    final inside = _ink(p, (b.x * k).floor(), (b.y * k).floor(), ((b.x + b.w) * k).ceil(), ((b.y + b.h) * k).ceil());
    final total = _ink(p, 0, 0, p.w, p.h);
    expect(inside, greaterThan(200));
    expect(total, inside);
    r.image.dispose();
  });

  test('a photo page draws the photo inside its slot, clipped to it', () async {
    final store = await testImageStore();
    final images = PrintImages(store);
    final photo = zine.pages[1].photo!; // page 2: Fit mode, landscape test photo
    final info = (await images.imageInfo(photo.imageId))!;
    final src = (await images.loadPrintSource(photo.imageId, info.w.toDouble(), info.h.toDouble()))!;
    final size = zinePageSize(zine);
    final r = await renderPageToImage(zine, 2, size.widthMm * k, target: RenderTarget.print, getImage: (_) => src);
    final p = await _pixels(r.image);
    final resolved = r.info.photo!;
    final c = resolved.clip;
    // The photo's quadrants are not paper (its centre has a cross, so sample off-centre); the page corner is.
    for (final (dx, dy) in [(-0.25, -0.25), (0.25, -0.25), (-0.25, 0.25), (0.25, 0.25)]) {
      final pw = src.w * resolved.scale, ph = src.h * resolved.scale; // photo size on the page, mm
      expect(_px(p, ((resolved.cx + dx * pw) * k).round(), ((resolved.cy + dy * ph) * k).round()), isNot([255, 255, 255]));
    }
    expect(_px(p, 1, 1), [255, 255, 255]);
    // Nothing outside the clip box.
    final outside = _ink(p, 0, 0, p.w, (c.y * k).floor() - 1) + _ink(p, 0, ((c.y + c.h) * k).ceil() + 1, p.w, p.h);
    expect(outside, 0);
    r.image.dispose();
    src.img.dispose();
  });

  test('a missing photo prints as blank paper and is reported', () async {
    final size = zinePageSize(zine);
    final r = await renderPageToImage(zine, 2, size.widthMm * k, target: RenderTarget.print);
    expect(r.info.missingImage, isTrue);
    final p = await _pixels(r.image);
    expect(_ink(p, 0, 0, p.w, p.h), 0);
    r.image.dispose();
  });

  test('rotate180 turns the whole page (mini-zine top row)', () async {
    final mini = goldenCases().firstWhere((c) => c.name == 'mini-a4').zine;
    final size = zinePageSize(mini);
    final up = await _pixels((await renderPageToImage(mini, 1, size.widthMm * k, target: RenderTarget.print, test: true)).image);
    final down =
        await _pixels((await renderPageToImage(mini, 1, size.widthMm * k, target: RenderTarget.print, test: true, rotate180: true)).image);
    var differ = 0;
    for (var y = 0; y < up.h; y += 3) {
      for (var x = 0; x < up.w; x += 3) {
        final a = _px(up, x, y), b = _px(down, up.w - 1 - x, up.h - 1 - y);
        if ((a[0] - b[0]).abs() > 40) differ++;
      }
    }
    expect(differ, lessThan(up.w * up.h / 9 * 0.01));
  });

  test('test pages show the arrow at the top and the page number', () async {
    final size = zinePageSize(zine);
    final p = await _pixels((await renderPageToImage(zine, 5, size.widthMm * k, target: RenderTarget.print, test: true)).image);
    final W = size.widthMm, H = size.heightMm;
    // Arrow tip area (centre, 12% down) and the big number (centre, 48% down) have ink.
    expect(_ink(p, ((W / 2 - 3) * k).round(), (H * 0.10 * k).round(), ((W / 2 + 3) * k).round(), (H * 0.12 * k).round()), greaterThan(0));
    expect(_ink(p, ((W * 0.3) * k).round(), (H * 0.4 * k).round(), ((W * 0.7) * k).round(), (H * 0.56 * k).round()), greaterThan(500));
  });

  test('pageTextLayout gives the cover title in bold, middle-aligned', () {
    final z = zine.copyWith(pages: [zine.pages[0].copyWith(title: 'Field Notes'), ...zine.pages.skip(1)]);
    final t = pageTextLayout(z, 1)!;
    expect(t.bold, isTrue);
    expect(t.valign, TextVAlign.middle);
    expect(t.lines, ['Field Notes']);
    final size = zinePageSize(z);
    expect(t.box.w, pageBoxes(PageRole.cover, size.widthMm, size.heightMm).title!.w);
  });

  test('every imposition cell is the page size', () {
    for (final c in goldenCases()) {
      final plan = impose(c.zine.format, c.zine.pageCount, c.zine.paper);
      final size = zinePageSize(c.zine);
      expect(plan.pageWidthMm, size.widthMm);
      expect(plan.pageHeightMm, size.heightMm);
    }
  });
}
