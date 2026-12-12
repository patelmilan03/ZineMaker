// Print-ready PDF built on the device with the `pdf` package (D3a). Dart port
// of web/src/pdf/pdf.ts (M4). Each zine page is rendered once at print DPI by
// the same renderer as the editor, then placed on the sheets the imposition
// describes. Photo pages are JPEG (quality 0.92, Android encoder, D3a); pages
// without a photo are lossless (Flate, like the web's PNG pages, D3).
//
// Only the low-level PDF API is used: images, lines and Helvetica text,
// written in the same order and units as the web's pdf-lib calls.

import 'dart:io' show ZLibCodec;
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:pdf/pdf.dart' as pdf;
// Low-level objects the public API doesn't export: an image stream that is
// already compressed, and a raw content stream. `pdf` is pinned to an exact
// version in pubspec.yaml so these internals can't shift under us.
// ignore: implementation_imports
import 'package:pdf/src/pdf/format/num.dart' as pdf_num;
// ignore: implementation_imports
import 'package:pdf/src/pdf/obj/object_stream.dart' as pdf_stream;
// ignore: implementation_imports
import 'package:pdf/src/pdf/obj/xobject.dart' as pdf_xobject;

import '../../domain/core/config.dart';
import '../../domain/core/imposition.dart';
import '../../domain/core/items.dart';
import '../../domain/core/layout.dart';
import '../../domain/core/model.dart';
import '../../domain/print/print_units.dart';
import '../../domain/print/zip.dart';
import '../images/images.dart';
import '../jpeg/jpeg_encoder.dart';
import '../render/render.dart';

class ExportCancelled implements Exception {
  const ExportCancelled();
}

class ExportFailed implements Exception {
  const ExportFailed(this.message);
  final String message;

  @override
  String toString() => message;
}

class BuiltPdf {
  const BuiltPdf({required this.bytes, required this.sheets, required this.sides});

  final Uint8List bytes;
  final int sheets;
  final int sides;
}

typedef OnProgress = void Function(double fraction, String label);

enum ImageFormat {
  jpeg('jpg'),
  png('png');

  const ImageFormat(this.ext);
  final String ext;
}

/// An image XObject whose bytes are already compressed (JPEG or Flate), so
/// nothing large is kept uncompressed until the PDF is saved.
class _ImageXObject extends pdf_xobject.PdfXObject {
  _ImageXObject(pdf.PdfDocument pdfDocument, {required int width, required int height, required String filter, required Uint8List data})
      : super(pdfDocument, '/Image', isBinary: true) {
    params['/Width'] = pdf_num.PdfNum(width);
    params['/Height'] = pdf_num.PdfNum(height);
    params['/BitsPerComponent'] = const pdf_num.PdfNum(8);
    params['/ColorSpace'] = const pdf.PdfName('/DeviceRGB');
    params['/Filter'] = pdf.PdfName(filter);
    buf.putBytes(data);
  }

  // Resource names must be PDF names (PdfXObject's default lacks the slash).
  @override
  String get name => '/I$objser';
}

/// RGBA → RGB, Flate-compressed (runs in a background isolate).
Uint8List _flateRgb(Uint8List rgba) {
  final rgb = Uint8List(rgba.length ~/ 4 * 3);
  for (var i = 0, j = 0; i < rgba.length; i += 4, j += 3) {
    rgb[j] = rgba[i];
    rgb[j + 1] = rgba[i + 1];
    rgb[j + 2] = rgba[i + 2];
  }
  return Uint8List.fromList(ZLibCodec().encode(rgb));
}

String _n(double v) {
  // Plain decimal for PDF operators (no exponent).
  final s = v.toStringAsFixed(4);
  return s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s;
}

class PdfBuilder {
  PdfBuilder({required this.images, this.encoder = const AndroidJpegEncoder()});

  final PrintImages images;
  final JpegEncoder encoder;

  /// Decode the original photos for one page at the size they print.
  Future<Map<String, ImageSource>> _printSourcesFor(Zine zine, int pageNumber, double k) async {
    final page = zine.pages[pageNumber - 1];
    final size = zinePageSize(zine);
    final slot = pageBoxes(pageRole(zine, pageNumber), size.widthMm, size.heightMm, fullBleed: zine.pageFullBleed(pageNumber)).photo;
    final wanted = <(Box, Photo)>[
      if (slot != null && page.photo != null) (slot, page.photo!),
      for (final it in page.items)
        if (it.kind == ItemKind.photo && it.photo != null) (contentBox(it, size.widthMm, size.heightMm), it.photo!),
    ];
    // One decode per image, at the largest size any use of it prints.
    final sizes = <String, (double, double)>{};
    for (final (box, photo) in wanted) {
      final info = await images.imageInfo(photo.imageId);
      if (info == null) continue;
      final r = resolvePhoto(box, photo, info.w.toDouble(), info.h.toDouble());
      final w = info.w * r.scale * k;
      final prev = sizes[photo.imageId];
      if (prev == null || w > prev.$1) sizes[photo.imageId] = (w, info.h * r.scale * k);
    }
    final out = <String, ImageSource>{};
    for (final e in sizes.entries) {
      final src = await images.loadPrintSource(e.key, e.value.$1, e.value.$2);
      if (src != null) out[e.key] = src;
    }
    return out;
  }

  /// One picture per zine page, in reading order (page 1 is the cover), upright
  /// and at print resolution, in a zip. For sharing on screen; print the PDF.
  Future<Uint8List> buildImages(Zine zine, ImageFormat format, {OnProgress? onProgress, bool Function()? isCancelled}) async {
    onProgress?.call(0, 'Preparing…');
    final k = printSettings.dpi / 25.4;
    final widthPx = zinePageSize(zine).widthMm * k;
    final digits = '${zine.pageCount}'.length;
    final quality = (printSettings.jpegQuality * 100).round();
    final entries = <({String name, Uint8List bytes})>[];
    for (var p = 1; p <= zine.pageCount; p++) {
      if (isCancelled?.call() ?? false) throw const ExportCancelled();
      onProgress?.call((p - 1) / zine.pageCount, 'Rendering page $p of ${zine.pageCount}');
      final sources = await _printSourcesFor(zine, p, k);
      final rendered = await renderPageToImage(zine, p, widthPx, target: RenderTarget.print, getImage: (id) => sources[id]);
      for (final src in sources.values) {
        src.img.dispose();
      }
      final w = rendered.image.width, h = rendered.image.height;
      final data = await rendered.image.toByteData(format: format == ImageFormat.png ? ui.ImageByteFormat.png : ui.ImageByteFormat.rawRgba);
      rendered.image.dispose();
      if (data == null) throw const ExportFailed('Couldn’t draw a page (the image may be too large for this device).');
      var bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      if (format == ImageFormat.jpeg) bytes = (await encoder.encode(bytes, w, h, quality: quality)).bytes;
      entries.add((name: 'page-${'$p'.padLeft(digits, '0')}.${format.ext}', bytes: bytes));
    }
    onProgress?.call(0.98, 'Bundling pages…');
    final zip = zipStore(entries);
    onProgress?.call(1, 'Done');
    return zip;
  }

  Future<BuiltPdf> build(Zine zine, {bool test = false, OnProgress? onProgress, bool Function()? isCancelled}) async {
    onProgress?.call(0, 'Preparing…');
    final plan = impose(zine.format, zine.pageCount, zine.paper);
    final dpi = test ? printSettings.testSheetDpi : printSettings.dpi;
    final k = dpi / 25.4;
    final doc = pdf.PdfDocument();
    // Constructing the info object registers it as the document's /Info.
    pdf.PdfInfo(
      doc,
      title: test ? '${zine.name} (fold test)' : zine.name,
      creator: app.name,
      producer: '${app.name}, rendered on-device',
    );

    final rotation = <int, int>{};
    for (final s in plan.sides) {
      for (final c in s.cells) {
        rotation[c.page] = c.rotation;
      }
    }

    final total = zine.pageCount + plan.sides.length;
    var done = 0;
    final embedded = <int, _ImageXObject>{};
    final quality = (printSettings.jpegQuality * 100).round();

    for (var p = 1; p <= zine.pageCount; p++) {
      if (isCancelled?.call() ?? false) throw const ExportCancelled();
      onProgress?.call(done / total, 'Rendering page $p of ${zine.pageCount}');
      final sources = test ? const <String, ImageSource>{} : await _printSourcesFor(zine, p, k);
      ImageSource? getImage(String id) => sources[id];
      final rendered = await renderPageToImage(zine, p, plan.pageWidthMm * k,
          target: RenderTarget.print, getImage: getImage, test: test, rotate180: rotation[p] == 180);
      for (final src in sources.values) {
        src.img.dispose();
      }
      final w = rendered.image.width, h = rendered.image.height;
      final data = await rendered.image.toByteData(format: ui.ImageByteFormat.rawRgba);
      rendered.image.dispose();
      if (data == null) throw const ExportFailed('Couldn’t draw a page (the image may be too large for this device).');
      final rgba = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      if (sources.isNotEmpty) {
        final jpeg = await encoder.encode(rgba, w, h, quality: quality);
        embedded[p] = _ImageXObject(doc, width: w, height: h, filter: '/DCTDecode', data: jpeg.bytes);
      } else {
        final flate = await Isolate.run(() => _flateRgb(rgba));
        embedded[p] = _ImageXObject(doc, width: w, height: h, filter: '/FlateDecode', data: flate);
      }
      done++;
    }

    final helv = test ? pdf.PdfFont.helvetica(doc) : null;
    final cut = printSettings.cutLine;
    final gray = pdf.PdfColor(cut.gray, cut.gray, cut.gray);
    final sheetW = plan.sheetWidthMm * ptPerMm;
    final sheetH = plan.sheetHeightMm * ptPerMm;
    ({double x, double y}) pt(double xMm, double yMm) => (x: xMm * ptPerMm, y: sheetH - yMm * ptPerMm);

    for (final side in plan.sides) {
      onProgress?.call(done / total, 'Placing pages on sheets');
      final page = pdf.PdfPage(doc, pageFormat: pdf.PdfPageFormat(sheetW, sheetH));

      // Page images, as pdf-lib's drawImage writes them: q w 0 0 h x y cm /Xn Do Q.
      // They go first into the page's content stream; lines and text follow.
      final g = page.getGraphics();
      final imageOps = page.contents.last as pdf_stream.PdfObjectStream;
      page.altered = true;
      for (final cell in side.cells) {
        final img = embedded[cell.page]!;
        page.addXObject(img);
        final x = cell.xMm * ptPerMm;
        final y = sheetH - (cell.yMm + cell.heightMm) * ptPerMm;
        imageOps.buf.putString(
            'q ${_n(cell.widthMm * ptPerMm)} 0 0 ${_n(cell.heightMm * ptPerMm)} ${_n(x)} ${_n(y)} cm ${img.name} Do Q\n');
      }

      void line(({double x, double y}) a, ({double x, double y}) b, double width, pdf.PdfColor color, [List<num>? dash]) {
        g
          ..saveContext()
          ..setStrokeColor(color)
          ..setLineWidth(width);
        if (dash != null) g.setLineDashPattern(dash);
        g
          ..moveTo(a.x, a.y)
          ..lineTo(b.x, b.y)
          ..strokePath()
          ..restoreContext();
      }

      for (final m in side.marks) {
        line(pt(m.x1Mm, m.y1Mm), pt(m.x2Mm, m.y2Mm), cut.width, gray, cut.dash);
      }

      if (test && helv != null) {
        final label = plan.format == ZineFormat.mini
            ? 'Fold test · print one side · cut the dashed line'
            : 'Fold test · sheet ${side.sheetIndex + 1} of ${plan.sides.length ~/ 2} · ${side.side.key} side';
        const size = 8.0;
        final w = helv.stringMetrics(label).width * size;
        g
          ..setFillColor(gray)
          ..drawString(helv, size, label, (sheetW - w) / 2, 7 * ptPerMm);
        // 5 cm check line (D14g): measure it to confirm the sheet printed at 100%.
        final c = checkLine(plan.sheetWidthMm, plan.sheetHeightMm);
        const ink = pdf.PdfColor(0.2, 0.2, 0.22);
        line(pt(c.line.x1Mm, c.line.y1Mm), pt(c.line.x2Mm, c.line.y2Mm), 0.75, ink);
        for (final t in c.ticks) {
          line(pt(t.x1Mm, t.y1Mm), pt(t.x2Mm, t.y2Mm), 0.75, ink);
        }
        const capSize = 7.0;
        final cw = helv.stringMetrics(c.caption).width * capSize;
        final cap = pt(c.captionXMm, c.captionYMm);
        g
          ..setFillColor(ink)
          ..drawString(helv, capSize, c.caption, cap.x - cw / 2, cap.y);
      }
      done++;
    }

    onProgress?.call(0.98, 'Saving PDF…');
    final bytes = await doc.save();
    onProgress?.call(1, 'Done');
    return BuiltPdf(
      bytes: bytes,
      sheets: plan.sides.length ~/ (plan.format == ZineFormat.mini ? 1 : 2),
      sides: plan.sides.length,
    );
  }
}
