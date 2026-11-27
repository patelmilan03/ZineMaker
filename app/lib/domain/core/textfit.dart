// Text wrapping and auto-fit. Dart port of web/src/core/textfit.ts (M2).
// Pure: the caller passes `measureEm(text)`, the text's advance width in em
// (width at font size 1). Measuring in em keeps line breaks identical on
// screen, at 300 DPI and on both platforms.

import 'config.dart';
import 'layout.dart';

typedef MeasureEm = double Function(String text);

class TextLayout {
  const TextLayout({
    required this.lines,
    required this.sizePt,
    required this.sizeMm,
    required this.lineMm,
    required this.heightMm,
    required this.fits,
  });

  final List<String> lines;
  final double sizePt;
  final double sizeMm;
  final double lineMm;
  final double heightMm;
  final bool fits;

  TextLayout withFits(bool fits) =>
      TextLayout(lines: lines, sizePt: sizePt, sizeMm: sizeMm, lineMm: lineMm, heightMm: heightMm, fits: fits);

  Map<String, Object?> toJson() =>
      {'lines': lines, 'sizePt': sizePt, 'sizeMm': sizeMm, 'lineMm': lineMm, 'heightMm': heightMm, 'fits': fits};
}

/// Courier Prime width: a fixed advance per Unicode code point, regular and
/// bold (D11e). Only Courier Prime's own characters are allowed in zines (D13f).
double courierMeasureEm(String text) => text.runes.length * typeSettings.advanceEm;

final _spaces = RegExp(r' +');

/// Wrap text into lines no wider than maxEm. Honours explicit newlines.
List<String> wrapText(String text, double maxEm, MeasureEm measureEm) {
  final lines = <String>[];
  final paragraphs = text.replaceAll('\r', '').split('\n');
  for (final para in paragraphs) {
    if (para.trim().isEmpty) {
      lines.add('');
      continue;
    }
    final words = para.split(_spaces).where((w) => w.isNotEmpty);
    var line = '';
    for (final word in words) {
      final candidate = line.isNotEmpty ? '$line $word' : word;
      if (measureEm(candidate) <= maxEm) {
        line = candidate;
        continue;
      }
      if (line.isNotEmpty) lines.add(line);
      // A single word longer than the line: break it by characters (code points).
      if (measureEm(word) > maxEm) {
        var chunk = '';
        for (final rune in word.runes) {
          final ch = String.fromCharCode(rune);
          if (measureEm(chunk + ch) > maxEm && chunk.isNotEmpty) {
            lines.add(chunk);
            chunk = ch;
          } else {
            chunk += ch;
          }
        }
        line = chunk;
      } else {
        line = word;
      }
    }
    lines.add(line);
  }
  // Trailing empty lines add height but no ink: drop them.
  while (lines.length > 1 && lines.last.isEmpty) {
    lines.removeLast();
  }
  return lines;
}

/// Lay text out at a fixed size inside a box (mm).
TextLayout layoutAt(String text, Box box, double sizePt, double lineHeight, MeasureEm measureEm) {
  final sizeMm = sizePt * mmPerPt;
  final lines = wrapText(text, box.w / sizeMm, measureEm);
  final lineMm = sizeMm * lineHeight;
  final heightMm = lines.length * lineMm;
  return TextLayout(lines: lines, sizePt: sizePt, sizeMm: sizeMm, lineMm: lineMm, heightMm: heightMm, fits: heightMm <= box.h + 0.01);
}

/// Largest size between min and max (step 0.25pt) at which the text fits.
/// If even the minimum overflows, returns the minimum with fits=false.
/// [maxLines] null means no line limit (Infinity on the web).
TextLayout fitText(String text, Box box, double minPt, double maxPt, double lineHeight, MeasureEm measureEm, {int? maxLines}) {
  bool ok(TextLayout r) => r.fits && (maxLines == null || r.lines.length <= maxLines);
  final top = layoutAt(text, box, maxPt, lineHeight, measureEm);
  if (ok(top)) return top;
  final bottom = layoutAt(text, box, minPt, lineHeight, measureEm);
  if (!ok(bottom)) return bottom.withFits(false);
  // JavaScript's Math.round(x) is floor(x + 0.5); sizes are positive here.
  var lo = (minPt * 4 + 0.5).floor();
  var hi = (maxPt * 4 + 0.5).floor();
  var best = bottom;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final r = layoutAt(text, box, mid / 4, lineHeight, measureEm);
    if (ok(r)) {
      best = r;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return best;
}
