// Pure parts of the print pipeline, ported from the web (M3, M4):
// image sizing (web/src/images/sizing.ts), the fold test sheet's 5 cm check
// line (web/src/pdf/testsheet.ts, D14g) and PDF file names
// (web/src/pdf/filename.ts). Millimetres, top-left origin.

import 'dart:math' as math;

import '../core/config.dart';
import '../core/model.dart';

// ---------------------------------------------------------------- image sizing

/// JavaScript's Math.round for positive numbers.
int _round(double v) => (v + 0.5).floor();

/// Editing preview: long edge at most [imageSettings.previewMaxEdge], never upscaled.
({int pw, int ph}) previewSize(int w, int h) {
  final k = math.min(1.0, imageSettings.previewMaxEdge / math.max(w, h));
  return (pw: math.max(1, _round(w * k)), ph: math.max(1, _round(h * k)));
}

/// Pixels to decode an original at for print: enough to cover drawW × drawH
/// (device px at print DPI) with 5% headroom, never more than the original.
({int w, int h}) printDecodeSize(int w, int h, double drawW, double drawH) {
  final k = math.min(1.0, math.max(drawW / w, drawH / h) * 1.05);
  return (w: math.max(1, _round(w * k)), h: math.max(1, _round(h * k)));
}

// ---------------------------------------------------------------- check line

const checkLineMm = 50.0;
const _lineFromBottomMm = 12.0;
const _tickMm = 3.0;
const _captionGapMm = 2.5;

class MmLine {
  const MmLine({required this.x1Mm, required this.y1Mm, required this.x2Mm, required this.y2Mm});

  final double x1Mm;
  final double y1Mm;
  final double x2Mm;
  final double y2Mm;
}

class CheckLine {
  const CheckLine({required this.line, required this.ticks, required this.caption, required this.captionXMm, required this.captionYMm});

  final MmLine line;
  final List<MmLine> ticks;
  final String caption;

  /// Caption baseline, centred on the line.
  final double captionXMm;
  final double captionYMm;
}

/// A 50.00 mm horizontal line with end ticks, centred, 12 mm above the
/// bottom edge, with a caption above it. Drawn on every test-sheet side.
CheckLine checkLine(double sheetWidthMm, double sheetHeightMm) {
  final x1 = (sheetWidthMm - checkLineMm) / 2;
  final x2 = x1 + checkLineMm;
  final y = sheetHeightMm - _lineFromBottomMm;
  MmLine tick(double x) => MmLine(x1Mm: x, y1Mm: y - _tickMm / 2, x2Mm: x, y2Mm: y + _tickMm / 2);
  return CheckLine(
    line: MmLine(x1Mm: x1, y1Mm: y, x2Mm: x2, y2Mm: y),
    ticks: [tick(x1), tick(x2)],
    caption: '5 cm: if this measures 5 cm, you printed at 100%',
    captionXMm: sheetWidthMm / 2,
    captionYMm: y - _tickMm / 2 - _captionGapMm,
  );
}

// ---------------------------------------------------------------- file name

final _nonSlug = RegExp('[^a-z0-9]+');
final _edgeDashes = RegExp(r'^-+|-+$');

/// The zine's name in letters, digits and dashes.
String safeFilename(String name) {
  var base = (name.isEmpty ? 'zine' : name).toLowerCase().replaceAll(_nonSlug, '-').replaceAll(_edgeDashes, '');
  if (base.length > 40) base = base.substring(0, 40);
  return base.isEmpty ? 'zine' : base;
}

/// Slug of the zine name, the paper, and a suffix for the fold test sheet.
String pdfFilename(String name, Paper paper, {required bool test}) => '${safeFilename(name)}${test ? '-fold-test' : ''}-${paper.key}.pdf';

/// Sheet pictures: one side saves as `<name>-<paper>.jpg` / `.png`; several
/// sides go in `<name>-<paper>-jpeg.zip` / `-png.zip`.
String imagesFilename(String name, Paper paper, String format, {required bool zipped}) =>
    pdfFilename(name, paper, test: false)
        .replaceFirst(RegExp(r'\.pdf$'), zipped ? '-$format.zip' : (format == 'jpeg' ? '.jpg' : '.png'));

/// Convenience for a whole zine.
String zinePdfFilename(Zine zine, {required bool test}) => pdfFilename(zine.name, zine.paper, test: test);
