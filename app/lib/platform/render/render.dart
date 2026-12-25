// Draws one zine page onto a dart:ui Canvas. Dart port of
// web/src/render/render.ts (M4), which is itself the demo's render.js.
// The same function paints the editor, thumbnails, the 3D preview and the
// 300 DPI export, so the printed page matches the screen (D2c).
//
// Line breaks come from textfit with courierMeasureEm (D11e), never from
// Flutter's text engine; Flutter only draws each line at the given baseline.
// Canvas 2D's textBaseline values map to a paragraph's box like this:
// 'alphabetic' puts the paragraph's alphabetic baseline on y, 'top' puts the
// paragraph top on y, 'middle' centres it, 'bottom' puts its bottom on y.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/core/config.dart';
import '../../domain/core/items.dart';
import '../../domain/core/layout.dart';
import '../../domain/core/model.dart';
import '../../domain/core/rich_text.dart';
import '../../domain/core/textfit.dart';
import 'decor.dart';

enum RenderTarget { screen, thumb, print }

/// A decoded photo: the drawable plus the ORIGINAL pixel size (for the maths).
class ImageSource {
  const ImageSource(this.img, this.w, this.h);

  final ui.Image img;
  final double w;
  final double h;
}

enum TextAlign { left, center }

enum TextVAlign { top, middle, bottom }

class PageTextLayout {
  const PageTextLayout(
    this.layout, {
    required this.box,
    required this.bold,
    required this.align,
    required this.valign,
    required this.text,
    required this.font,
    required this.marks,
    required this.plain,
    this.label,
  });

  final RichTextLayout layout;
  final Box box;
  final bool bold; // the block's base weight (cover titles are bold)
  final BlockAlign align;
  final TextVAlign valign;
  final String text; // the block's text (marks index into it)
  final FontId font;
  final List<Mark> marks;

  /// Courier Prime, no marks, usual alignment: drawn line by line as before.
  final bool plain;

  /// The white label behind a cover title.
  final Box? label;

  List<String> get lines => layout.lines;
  double get sizeMm => layout.sizeMm;
  double get lineMm => layout.lineMm;
  double get heightMm => layout.heightMm;
  bool get fits => layout.fits;
}

class DrawInfo {
  DrawInfo(this.role);

  final PageRole role;
  ResolvedPhoto? photo;
  PageTextLayout? text;
  bool missingImage = false;
}

typedef GetImage = ImageSource? Function(String imageId);

/// Parses '#rrggbb'.
ui.Color hexColor(String hex, [double opacity = 1]) {
  final v = int.parse(hex.substring(1), radix: 16);
  return ui.Color.fromARGB((opacity * 255).round().clamp(0, 255), (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff);
}

// ---------------------------------------------------------------- text layout

class _Block {
  const _Block(this.text, this.part, this.box, this.bold, this.align, this.valign);
  final String text;
  final TextPart part;
  final Box box;
  final bool bold;
  final BlockAlign align;
  final TextVAlign valign;
}

List<Mark> _marks(_Block b, Page page) => normalizeMarks(b.text, page.textStyle?.marksFor(b.part));

CharEm _measure(_Block b, Page page) => styledCharEm(fontOf(page.textStyle), b.bold, _marks(b, page));

PageTextLayout _finish(_Block b, Page page, RichTextLayout t) {
  final font = fontOf(page.textStyle);
  final marks = _marks(b, page);
  final align = page.textStyle?.align ?? b.align;
  final plain = font == defaultFont && marks.isEmpty && align == b.align;
  return PageTextLayout(t, box: b.box, bold: b.bold, align: align, valign: b.valign, text: b.text, font: font, marks: marks, plain: plain);
}

/// A cover title on a white label near the bottom of a full-page photo.
PageTextLayout _labelTitle(Page page, double W, double H) {
  final m = W * 0.07, w = W * 0.78;
  final b = _Block(page.title, TextPart.title, Box(x: m, y: 0, w: w, h: H * 0.34), true, BlockAlign.left, TextVAlign.middle);
  final r = titleRangePt(W, label: true);
  final t = _finish(b, page, fitRichText(b.text, b.box, r.min, r.max, 1.12, _measure(b, page), maxLines: typeSettings.label.maxLines));
  final pad = t.sizeMm * 0.32;
  final h = math.min(t.heightMm, b.box.h);
  final y = H - m - pad - h;
  return PageTextLayout(t.layout,
      box: Box(x: m + pad, y: y, w: w, h: h),
      bold: t.bold,
      align: t.align,
      valign: t.valign,
      text: t.text,
      font: t.font,
      marks: t.marks,
      plain: t.plain,
      label: Box(x: m, y: y - pad, w: w + 2 * pad, h: h + 2 * pad));
}

/// Text layout for a page, in mm. Used both to draw and by the editor to
/// decide whether more typing still fits. [page] overrides the stored page.
PageTextLayout? pageTextLayout(Zine zine, int pageNumber, [Page? page]) {
  page ??= zine.pages[pageNumber - 1];
  final role = pageRole(zine, pageNumber);
  final size = zinePageSize(zine);
  final W = size.widthMm, H = size.heightMm;
  final boxes = boxesOf(zine, pageNumber);
  final lh = typeSettings.lineHeight;
  switch (role) {
    case PageRole.cover:
      if (page.title.isEmpty) return null;
      if (zine.pageFullBleed(pageNumber) && zine.titleStyleOrDefault == TitleStyle.label) return _labelTitle(page, W, H);
      final b = _Block(page.title, TextPart.title, boxes.title!, true, BlockAlign.left, TextVAlign.middle);
      final r = titleRangePt(W);
      return _finish(b, page, fitRichText(b.text, b.box, r.min, r.max, 1.12, _measure(b, page), maxLines: typeSettings.title.maxLines));
    case PageRole.text:
      if (page.textMode == TextMode.caption && page.caption.isNotEmpty) {
        final b = _Block(page.caption, TextPart.caption, boxes.caption!, false, BlockAlign.left, TextVAlign.bottom);
        return _finish(b, page, layoutRichAt(b.text, b.box, captionSizePt(W), lh, _measure(b, page)));
      }
      if (page.textMode == TextMode.full && page.body.isNotEmpty) {
        final b = _Block(page.body, TextPart.body, boxes.full!, false, BlockAlign.left, TextVAlign.top);
        final r = fullTextRangePt(W, page.textSize);
        return _finish(b, page, fitRichText(b.text, b.box, r.min, r.max, lh, _measure(b, page)));
      }
      return null;
    case PageRole.back:
      if (page.backMode != BackMode.text || page.backText.isEmpty) return null;
      final b = _Block(page.backText, TextPart.backText, boxes.back!, false, BlockAlign.center, TextVAlign.middle);
      return _finish(b, page, layoutRichAt(b.text, b.box, backSizePt(W), lh, _measure(b, page)));
    case PageRole.photo:
      return null;
  }
}

// ---------------------------------------------------------------- drawing text

const _fallbackFamilies = ['Courier New', 'Courier', 'monospace'];

/// Draws one line of text. [x] is the left edge or the centre ([align]);
/// [y] is placed per [baseline] like Canvas 2D's textBaseline.
void _fillText(
  ui.Canvas canvas,
  String text,
  double x,
  double y, {
  required double sizePx,
  required bool bold,
  required ui.Color color,
  String family = 'Courier Prime',
  List<String> fallback = _fallbackFamilies,
  TextAlign align = TextAlign.left,
  String baseline = 'alphabetic',
  double outlinePx = 0,
}) {
  if (text.isEmpty || sizePx <= 0) return;
  final builder = ui.ParagraphBuilder(ui.ParagraphStyle(textDirection: ui.TextDirection.ltr, maxLines: 1))
    ..pushStyle(ui.TextStyle(
      color: outlinePx > 0 ? null : color,
      foreground: outlinePx > 0 ? _outlinePaint(color, outlinePx) : null,
      fontFamily: family,
      fontFamilyFallback: fallback,
      fontSize: sizePx,
      fontWeight: bold ? ui.FontWeight.w700 : ui.FontWeight.w400,
    ))
    ..addText(text);
  final p = builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
  final width = p.maxIntrinsicWidth;
  final left = align == TextAlign.center ? x - width / 2 : x;
  final top = switch (baseline) {
    'top' => y,
    'middle' => y - p.height / 2,
    'bottom' => y - p.height,
    _ => y - p.alphabeticBaseline,
  };
  canvas.drawParagraph(p, ui.Offset(left, top));
  p.dispose();
}

/// Hollow lettering: only the outline is drawn, so the photo shows through.
const _outlineEm = 0.045;

ui.Paint _outlinePaint(ui.Color color, double widthPx) => ui.Paint()
  ..color = color
  ..style = ui.PaintingStyle.stroke
  ..strokeJoin = ui.StrokeJoin.round
  ..strokeWidth = widthPx;

ui.FontWeight _weight(int w) => switch (w) {
      900 => ui.FontWeight.w900,
      700 => ui.FontWeight.w700,
      _ => ui.FontWeight.w400,
    };

/// Draws one run at a left x and alphabetic baseline y, glyph advances only
/// (no kerning or ligatures), so it covers exactly the measured width.
void fillRun(ui.Canvas canvas, String text, double x, double y,
    {required double sizePx, required FontId font, required bool bold, required ui.Color color, double outlinePx = 0}) {
  if (text.trim().isEmpty || sizePx <= 0) return;
  final builder = ui.ParagraphBuilder(ui.ParagraphStyle(textDirection: ui.TextDirection.ltr, maxLines: 1))
    ..pushStyle(ui.TextStyle(
      color: outlinePx > 0 ? null : color,
      foreground: outlinePx > 0 ? _outlinePaint(color, outlinePx) : null,
      fontFamily: font.family,
      fontFamilyFallback: _fallbackFamilies,
      fontSize: sizePx,
      fontWeight: _weight(bold ? font.bold : font.regular),
      fontFeatures: const [ui.FontFeature.disable('kern'), ui.FontFeature.disable('liga'), ui.FontFeature.disable('calt')],
    ))
    ..addText(text);
  final p = builder.build()..layout(const ui.ParagraphConstraints(width: double.infinity));
  canvas.drawParagraph(p, ui.Offset(x, y - p.alphabeticBaseline));
  p.dispose();
}

void _drawTextLayout(ui.Canvas canvas, PageTextLayout t, double k, ui.Color color, {bool outline = false}) {
  final box = t.box;
  final outlinePx = outline ? math.max(t.sizeMm * k * _outlineEm, 1.0) : 0.0;
  var top = box.y;
  if (t.valign == TextVAlign.bottom) top = box.y + box.h - t.heightMm;
  if (t.valign == TextVAlign.middle) top = box.y + (box.h - t.heightMm) / 2;
  canvas.save();
  canvas.clipRect(ui.Rect.fromLTWH(box.x * k, (box.y - t.sizeMm) * k, box.w * k, (box.h + 2 * t.sizeMm) * k));
  if (t.plain) {
    // Unstyled Courier Prime: exactly the original drawing.
    final center = t.align == BlockAlign.center;
    final x = center ? box.x + box.w / 2 : box.x;
    for (var i = 0; i < t.lines.length; i++) {
      final baseline = top + i * t.lineMm + t.lineMm / 2 + t.sizeMm * 0.3;
      _fillText(canvas, t.lines[i], x * k, baseline * k,
          sizePx: t.sizeMm * k, bold: t.bold, color: color, align: center ? TextAlign.center : TextAlign.left, outlinePx: outlinePx);
    }
    canvas.restore();
    return;
  }
  final charEm = styledCharEm(t.font, t.bold, t.marks);
  final paint = ui.Paint()..color = color;
  for (var i = 0; i < t.layout.rich.length; i++) {
    final baseline = top + i * t.lineMm + t.lineMm / 2 + t.sizeMm * 0.3;
    final runs = lineRuns(t.text, t.layout.rich[i],
        align: t.align, x: box.x, w: box.w, sizeMm: t.sizeMm, charEm: charEm, marks: t.marks, baseBold: t.bold);
    for (final run in runs) {
      final x = run.x * k, y = baseline * k;
      if (run.italic) {
        canvas.save();
        canvas.translate(x, y);
        canvas.transform(Float64List.fromList([1, 0, 0, 0, -italicSkew, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
        fillRun(canvas, run.text, 0, 0, sizePx: t.sizeMm * k, font: t.font, bold: run.bold, color: color, outlinePx: outlinePx);
        canvas.restore();
      } else {
        fillRun(canvas, run.text, x, y, sizePx: t.sizeMm * k, font: t.font, bold: run.bold, color: color, outlinePx: outlinePx);
      }
      if (run.underline) {
        final th = math.max(underlineThicknessEm * t.sizeMm * k, 0.5);
        final r = ui.Rect.fromLTWH(x, (baseline + underlineOffsetEm * t.sizeMm) * k, run.w * k, th);
        if (outline) {
          canvas.drawRect(r, _outlinePaint(color, math.max(th * 0.4, 1.0)));
        } else {
          canvas.drawRect(r, paint);
        }
      }
    }
  }
  canvas.restore();
}

// ---------------------------------------------------------------- backgrounds

/// Square grid or dot grid across the whole page, centred so the margins
/// are even. Line and dot sizes are real millimetres; on screen they are
/// kept at least about one device pixel so they stay visible.
void drawBackground(ui.Canvas canvas, BackgroundSettings? bg, double W, double H, double k, RenderTarget target) {
  if (bg == null || bg.pattern == PatternKey.none) return;
  final s = bg.spacingMm;
  if (!(s > 0) || s * k < 2.5) return; // too dense to read at this size
  final hex = (background.colors[bg.color] ?? background.colors[InkKey.grey]!).hex;
  final nx = (W / s + 1e-6).floor();
  final ny = (H / s + 1e-6).floor();
  final x0 = (W - nx * s) / 2;
  final y0 = (H - ny * s) / 2;
  final screen = target != RenderTarget.print;
  // Fade very dense grids (tiny thumbnails) so they read as texture, not a mesh.
  final density = math.min(1.0, math.max(0.35, (s * k - 2.5) / 6));
  final alpha = math.max(0.0, math.min(1.0, bg.opacity)) * density;
  final color = hexColor(hex, alpha);
  final path = ui.Path();
  if (bg.pattern == PatternKey.squares) {
    final lw = screen ? math.max(background.lineMm * k, 0.75) : background.lineMm * k;
    double snap(double v) => screen && lw < 1.5 ? v.roundToDouble() + 0.5 : v;
    for (var i = 0; i <= nx; i++) {
      final x = snap((x0 + i * s) * k);
      path
        ..moveTo(x, 0)
        ..lineTo(x, H * k);
    }
    for (var j = 0; j <= ny; j++) {
      final y = snap((y0 + j * s) * k);
      path
        ..moveTo(0, y)
        ..lineTo(W * k, y);
    }
    canvas.drawPath(
      path,
      ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = lw
        ..color = color,
    );
  } else if (bg.pattern == PatternKey.dots) {
    final r = screen ? math.max((background.dotMm / 2) * k, 0.75) : (background.dotMm / 2) * k;
    for (var i = 0; i <= nx; i++) {
      for (var j = 0; j <= ny; j++) {
        path.addOval(ui.Rect.fromCircle(center: ui.Offset((x0 + i * s) * k, (y0 + j * s) * k), radius: r));
      }
    }
    canvas.drawPath(path, ui.Paint()..color = color);
  }
}

// ---------------------------------------------------------------- photos

ResolvedPhoto _drawPhoto(ui.Canvas canvas, Box slot, Photo photo, ImageSource src, double k, ui.Color? matColor) {
  final r = resolvePhoto(slot, photo, src.w, src.h);
  if (matColor != null) {
    // Plain border: clear the grid in a band around the photo as it appears.
    final b = math.max(r.clip.x - slot.x, 0.5);
    canvas.save();
    canvas.clipRect(ui.Rect.fromLTWH(slot.x * k, slot.y * k, slot.w * k, slot.h * k));
    canvas.translate(r.cx * k, r.cy * k);
    canvas.rotate(r.angle);
    final mw = (src.w * r.scale + 2 * b) * k;
    final mh = (src.h * r.scale + 2 * b) * k;
    canvas.drawRect(ui.Rect.fromLTWH(-mw / 2, -mh / 2, mw, mh), ui.Paint()..color = matColor);
    canvas.restore();
    // Zoomed past the frame, the photo overflows its box, so this band
    // already covers the whole slot and leaves a plain border round the box.
  }
  canvas.save();
  canvas.clipRect(ui.Rect.fromLTWH(r.clip.x * k, r.clip.y * k, r.clip.w * k, r.clip.h * k));
  canvas.translate(r.cx * k, r.cy * k);
  canvas.rotate(r.angle);
  final dw = src.w * r.scale * k;
  final dh = src.h * r.scale * k;
  canvas.drawImageRect(
    src.img,
    ui.Rect.fromLTWH(0, 0, src.img.width.toDouble(), src.img.height.toDouble()),
    ui.Rect.fromLTWH(-dw / 2, -dh / 2, dw, dh),
    ui.Paint()..filterQuality = ui.FilterQuality.high,
  );
  canvas.restore();
  return r;
}

/// Dashed rectangle outline, like Canvas 2D's setLineDash + strokeRect.
void _dashedRect(ui.Canvas canvas, ui.Rect rect, ui.Paint paint, double on, double off) {
  final outline = ui.Path()..addRect(rect);
  final dashed = ui.Path();
  for (final metric in outline.computeMetrics()) {
    var d = 0.0;
    while (d < metric.length) {
      dashed.addPath(metric.extractPath(d, math.min(d + on, metric.length)), ui.Offset.zero);
      d += on + off;
    }
  }
  canvas.drawPath(dashed, paint);
}

void _drawEmptySlot(ui.Canvas canvas, Box slot, double k, RenderTarget target) {
  canvas.drawRect(ui.Rect.fromLTWH(slot.x * k, slot.y * k, slot.w * k, slot.h * k), ui.Paint()..color = hexColor('#ecebf1'));
  final lw = math.max(1.0, slot.w * k * 0.006);
  _dashedRect(
    canvas,
    ui.Rect.fromLTWH(slot.x * k + lw, slot.y * k + lw, slot.w * k - 2 * lw, slot.h * k - 2 * lw),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = lw
      ..color = hexColor('#b9b6c8'),
    lw * 5,
    lw * 4,
  );
  // Simple picture glyph: frame, sun, hill.
  final s = math.min(slot.w, slot.h) * k * 0.16;
  final cx = (slot.x + slot.w / 2) * k;
  final cy = (slot.y + slot.h / 2) * k - (target == RenderTarget.screen ? s * 0.35 : 0);
  final glyph = ui.Paint()
    ..style = ui.PaintingStyle.stroke
    ..strokeWidth = math.max(1.0, s * 0.08)
    ..strokeJoin = ui.StrokeJoin.round
    ..color = hexColor('#7d7a90');
  canvas.drawRect(ui.Rect.fromLTWH(cx - s, cy - s * 0.75, s * 2, s * 1.5), glyph);
  canvas.drawCircle(ui.Offset(cx + s * 0.45, cy - s * 0.25), s * 0.18, glyph);
  canvas.drawPath(
    ui.Path()
      ..moveTo(cx - s, cy + s * 0.55)
      ..lineTo(cx - s * 0.3, cy - s * 0.05)
      ..lineTo(cx + s * 0.2, cy + s * 0.4)
      ..lineTo(cx + s * 0.5, cy + s * 0.15)
      ..lineTo(cx + s, cy + s * 0.55),
    glyph,
  );
  final labelPx = math.max(11.0, s * 0.42);
  // The words are about five times as wide as they are high; small places show the picture alone.
  if (target == RenderTarget.screen && slot.w * k > labelPx * 6) {
    // Nunito arrives with the app screens (M6); until then the system sans-serif.
    _fillText(canvas, 'Add photo', cx, cy + s * 1.25,
        sizePx: labelPx,
        bold: true,
        color: hexColor('#5d5b6e'),
        family: 'Nunito',
        fallback: const ['sans-serif'],
        align: TextAlign.center,
        baseline: 'middle');
  }
}

void _drawHint(ui.Canvas canvas, String text, Box box, double k, {TextAlign align = TextAlign.left, TextVAlign valign = TextVAlign.top}) {
  final size = math.max(10.0, math.min(box.w * k * 0.075, 16.0));
  final x = align == TextAlign.center ? (box.x + box.w / 2) * k : box.x * k;
  final y = switch (valign) {
    TextVAlign.bottom => (box.y + box.h) * k,
    TextVAlign.middle => (box.y + box.h / 2) * k,
    TextVAlign.top => box.y * k,
  };
  _fillText(canvas, text, x, y, sizePx: size, bold: false, color: hexColor('#a9a6b8'), align: align, baseline: valign.name);
}

// ---------------------------------------------------------------- test page

void _drawTestPage(ui.Canvas canvas, Zine zine, int pageNumber, double W, double H, double k) {
  final role = pageRole(zine, pageNumber);
  canvas.drawRect(
    ui.Rect.fromLTWH(3 * k, 3 * k, (W - 6) * k, (H - 6) * k),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, 0.4 * k)
      ..color = hexColor('#9a98a8'),
  );
  final ink = hexColor('#1d1c22');
  _fillText(canvas, '$pageNumber', (W / 2) * k, H * 0.48 * k,
      sizePx: W * 0.42 * k, bold: true, color: ink, align: TextAlign.center, baseline: 'middle');
  final label = switch (role) {
    PageRole.cover => 'FRONT COVER',
    PageRole.back => 'BACK COVER',
    PageRole.photo => 'photo page',
    PageRole.text => 'text page',
  };
  _fillText(canvas, label, (W / 2) * k, H * 0.74 * k,
      sizePx: W * 0.075 * k, bold: true, color: ink, align: TextAlign.center, baseline: 'middle');
  // "this way up" arrow
  final ax = (W / 2) * k;
  final ay = H * 0.12 * k;
  final as = W * 0.06 * k;
  canvas.drawPath(
    ui.Path()
      ..moveTo(ax, ay - as)
      ..lineTo(ax - as, ay + as * 0.2)
      ..lineTo(ax + as, ay + as * 0.2)
      ..close(),
    ui.Paint()..color = ink,
  );
  _fillText(canvas, 'top', ax, ay + as * 0.95, sizePx: W * 0.05 * k, bold: false, color: ink, align: TextAlign.center, baseline: 'middle');
}

// ---------------------------------------------------------------- main

/// Draw page [pageNumber] (1-based) of [zine] at [k] px per mm.
/// Returns info the editor needs (resolved photo for the DPI badge, text fit).
// ---------------------------------------------------------------- added items

/// Text layout for an added text item, in the item's own (unrotated) frame.
PageTextLayout? _itemTextLayout(PageItem item, Box box, double pageW) {
  if (item.text.isEmpty) return null;
  final range = fullTextRangePt(pageW, item.size);
  final t = fitRichText(item.text, box, range.min, range.max, typeSettings.lineHeight, styledCharEm(item.font, false, const []));
  return PageTextLayout(t,
      box: box,
      bold: false,
      align: item.align,
      valign: TextVAlign.middle,
      text: item.text,
      font: item.font,
      marks: const [],
      plain: item.font == defaultFont && (item.align == BlockAlign.left || item.align == BlockAlign.center));
}

void _drawItem(ui.Canvas canvas, PageItem item, double W, double H, double k, RenderTarget target, GetImage? getImage) {
  final b = itemBox(item, W, H);
  final box = contentBox(item, W, H);
  canvas.save();
  canvas.translate((b.x + b.w / 2) * k, (b.y + b.h / 2) * k);
  canvas.rotate(item.rotation * math.pi / 180);
  if (item.kind == ItemKind.photo) {
    final photo = item.photo;
    final src = photo == null ? null : getImage?.call(photo.pictureKey);
    if (photo != null && src != null) {
      _drawPhoto(canvas, box, photo, src, k, null);
    } else if (target != RenderTarget.print) {
      _drawEmptySlot(canvas, box, k, target);
    }
  } else {
    final t = _itemTextLayout(item, box, W);
    if (t != null) {
      _drawTextLayout(canvas, t, k, hexColor(item.color.hex));
    } else if (target == RenderTarget.screen) {
      _drawHint(canvas, 'Your text…', box, k, align: TextAlign.center, valign: TextVAlign.middle);
    }
  }
  canvas.restore();
}

DrawInfo drawPage(
  ui.Canvas canvas,
  Zine zine,
  int pageNumber, {
  required double k,
  RenderTarget target = RenderTarget.screen,
  GetImage? getImage,
  bool test = false,
}) {
  final size = zinePageSize(zine);
  final W = size.widthMm, H = size.heightMm;
  final page = zine.pages[pageNumber - 1];
  final role = pageRole(zine, pageNumber);
  final boxes = boxesOf(zine, pageNumber);
  final info = DrawInfo(role);
  final paper = hexColor(target == RenderTarget.print ? paperColor.print : paperColor.screen);

  canvas.save();
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, W * k, H * k), ui.Paint()..color = paper);

  if (test) {
    _drawTestPage(canvas, zine, pageNumber, W, H, k);
    canvas.restore();
    return info;
  }

  final bg = pageBackground(zine, pageNumber);
  drawBackground(canvas, bg, W, H, k, target);

  final slot = boxes.photo;
  if (slot != null) {
    final photo = page.photo;
    final src = photo == null ? null : getImage?.call(photo.pictureKey);
    if (photo != null && src != null) {
      final plainMat = photo.mode == PhotoMode.fit && bg.pattern != PatternKey.none && bg.photoMat == PhotoMat.plain;
      info.photo = _drawPhoto(canvas, slot, photo, src, k, plainMat ? paper : null);
    } else if (photo != null) {
      info.missingImage = true;
      if (target != RenderTarget.print) {
        canvas.drawRect(ui.Rect.fromLTWH(slot.x * k, slot.y * k, slot.w * k, slot.h * k), ui.Paint()..color = hexColor('#e4e2ec'));
      }
    } else if (target != RenderTarget.print) {
      _drawEmptySlot(canvas, slot, k, target);
    }
  }

  final t = pageTextLayout(zine, pageNumber);
  info.text = t;
  final label = t?.label;
  if (label != null) {
    canvas.drawRect(ui.Rect.fromLTWH(label.x * k, label.y * k, label.w * k, label.h * k), ui.Paint()..color = hexColor('#ffffff'));
    _drawTextLayout(canvas, t!, k, hexColor(inkColor));
  } else if (t != null && role == PageRole.cover && zine.pageFullBleed(pageNumber)) {
    final style = zine.titleStyleOrDefault;
    if (style != TitleStyle.none) {
      final ink = zine.titleInkOrDefault == TitleInk.black ? inkColor : '#ffffff';
      _drawTextLayout(canvas, t, k, hexColor(ink), outline: style == TitleStyle.outline);
    }
  } else if (t != null) {
    _drawTextLayout(canvas, t, k, hexColor(inkColor));
  } else if (target == RenderTarget.screen) {
    if (role == PageRole.cover) _drawHint(canvas, 'Title', boxes.title!, k, valign: TextVAlign.middle);
    if (role == PageRole.text && page.textMode == TextMode.caption) {
      _drawHint(canvas, 'Caption…', boxes.caption!, k, valign: TextVAlign.bottom);
    }
    if (role == PageRole.text && page.textMode == TextMode.full) _drawHint(canvas, 'Your text…', boxes.full!, k);
    if (role == PageRole.text && page.textMode == TextMode.blank && page.items.every((it) => it.parked) && page.stickers.isEmpty && page.drawing.isEmpty) {
      _drawHint(canvas, 'Blank page', Box(x: 0, y: 0, w: W, h: H), k, align: TextAlign.center, valign: TextVAlign.middle);
    }
  }

  for (final item in page.items) {
    if (!item.parked) _drawItem(canvas, item, W, H, k, target, getImage);
  }
  for (final s in page.stickers) {
    drawSticker(canvas, s, W, H, k);
  }
  for (final s in page.drawing) {
    drawStroke(canvas, s, W, H, k);
  }

  canvas.restore();
  return info;
}

/// The cover photo behind the title box as small RGBA pixels, so the title can
/// be black or white to suit it (#249). Null when no photo is there.
Future<Uint8List?> photoUnderTitle(Zine zine, GetImage getImage) async {
  final size = zinePageSize(zine);
  final boxes = pageBoxes(PageRole.cover, size.widthMm, size.heightMm, fullBleed: zine.pageFullBleed(1));
  final slot = boxes.photo, title = boxes.title;
  final photo = zine.pages.first.photo;
  final src = photo == null ? null : getImage(photo.pictureKey);
  if (photo == null || src == null || slot == null || title == null) return null;
  final k = 48 / size.widthMm;
  final w = math.max(1, (title.w * k).round()), h = math.max(1, (title.h * k).round());
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  // What shows through a transparent picture.
  canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = hexColor(paperColor.print));
  canvas.translate(-title.x * k, -title.y * k);
  _drawPhoto(canvas, slot, photo, src, k, null);
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data?.buffer.asUint8List();
}

/// Draws a page into a new image [widthPx] wide (height from the page's
/// aspect), optionally turned 180° for the top row of a mini-zine sheet.
Future<({ui.Image image, DrawInfo info})> renderPageToImage(
  Zine zine,
  int pageNumber,
  double widthPx, {
  RenderTarget target = RenderTarget.screen,
  GetImage? getImage,
  bool test = false,
  bool rotate180 = false,
}) async {
  final size = zinePageSize(zine);
  final k = widthPx / size.widthMm;
  final cw = math.max(1, (size.widthMm * k + 0.5).floor());
  final ch = math.max(1, (size.heightMm * k + 0.5).floor());
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  if (rotate180) {
    canvas.translate(cw.toDouble(), ch.toDouble());
    canvas.rotate(math.pi);
  }
  final info = drawPage(canvas, zine, pageNumber, k: k, target: target, getImage: getImage, test: test);
  final picture = recorder.endRecording();
  final image = await picture.toImage(cw, ch);
  picture.dispose();
  return (image: image, info: info);
}
