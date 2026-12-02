// Text wrapping and auto-fit. Dart port of web/src/core/textfit.ts (M2).
// Pure: the caller passes `measureEm(text)`, the text's advance width in em
// (width at font size 1). Measuring in em keeps line breaks identical on
// screen, at 300 DPI and on both platforms.

import 'config.dart';
import 'layout.dart';
import 'rich_text.dart';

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

// ---------------------------------------------------------------- rich text
// Port of the rich-text half of web/src/core/textfit.ts: the same wrapping
// rules, every character measured on its own, words kept as UTF-16 offsets.

class RichLine {
  const RichLine({required this.text, required this.words, required this.spaces, required this.paraEnd});

  final String text; // the words joined by single spaces
  final List<(int, int)> words; // UTF-16 [start, end) of each word
  final List<int> spaces; // offset of the space before each word (-1 first)
  final bool paraEnd; // last line of a paragraph: never justified

  Map<String, Object?> toJson() => {
        'text': text,
        'words': [
          for (final (a, b) in words) [a, b],
        ],
        'spaces': spaces,
        'paraEnd': paraEnd,
      };
}

class RichTextLayout extends TextLayout {
  const RichTextLayout({
    required super.lines,
    required super.sizePt,
    required super.sizeMm,
    required super.lineMm,
    required super.heightMm,
    required super.fits,
    required this.rich,
  });

  final List<RichLine> rich;

  @override
  RichTextLayout withFits(bool fits) =>
      RichTextLayout(lines: lines, sizePt: sizePt, sizeMm: sizeMm, lineMm: lineMm, heightMm: heightMm, fits: fits, rich: rich);

  @override
  Map<String, Object?> toJson() => {
        ...super.toJson(),
        'rich': [for (final l in rich) l.toJson()],
      };
}

class Cp {
  const Cp(this.cp, this.i, this.n);
  final int cp; // code point
  final int i; // UTF-16 offset
  final int n; // UTF-16 length
}

List<Cp> codePointsOf(String text, int from, int to) {
  final out = <Cp>[];
  var i = from;
  while (i < to) {
    final u = text.codeUnitAt(i);
    if (u >= 0xd800 && u <= 0xdbff && i + 1 < text.length) {
      final v = text.codeUnitAt(i + 1);
      if (v >= 0xdc00 && v <= 0xdfff) {
        out.add(Cp(0x10000 + ((u - 0xd800) << 10) + (v - 0xdc00), i, 2));
        i += 2;
        continue;
      }
    }
    out.add(Cp(u, i, 1));
    i += 1;
  }
  return out;
}

class _Word {
  _Word(this.cps, this.space);
  final List<Cp> cps;
  final int space;
}

List<RichLine> wrapRich(String text, double maxEm, CharEm charEm) {
  final lines = <RichLine>[];
  final str = text;
  double width(Cp c) => c.cp == 13 ? 0 : charEm(c.cp, c.i);
  String textOf(List<(int, int)> words) => [for (final (a, b) in words) str.substring(a, b).replaceAll('\r', '')].join(' ');
  var paraStart = 0;
  while (paraStart <= str.length) {
    var paraEnd = str.indexOf('\n', paraStart);
    if (paraEnd < 0) paraEnd = str.length;
    final para = str.substring(paraStart, paraEnd).replaceAll('\r', '');
    if (para.trim().isEmpty) {
      lines.add(const RichLine(text: '', words: [], spaces: [], paraEnd: true));
    } else {
      final words = <_Word>[];
      var cur = <Cp>[];
      var space = -1;
      var pendingSpace = -1;
      for (final c in codePointsOf(str, paraStart, paraEnd)) {
        if (c.cp == 32) {
          if (cur.isNotEmpty) {
            words.add(_Word(cur, space));
            cur = <Cp>[];
          }
          if (pendingSpace < 0) pendingSpace = c.i;
          continue;
        }
        if (cur.isEmpty) {
          space = words.isEmpty ? -1 : pendingSpace;
          pendingSpace = -1;
        }
        cur.add(c);
      }
      if (cur.isNotEmpty) words.add(_Word(cur, space));
      var line = <(int, int)>[];
      var spaces = <int>[];
      var lineW = 0.0;
      for (final w in words) {
        var wordW = 0.0;
        for (final c in w.cps) {
          wordW += width(c);
        }
        final start = w.cps.first.i;
        final last = w.cps.last;
        final end = last.i + last.n;
        if (line.isNotEmpty) {
          final spaceW = charEm(32, w.space);
          final candidate = lineW + spaceW + wordW;
          if (candidate <= maxEm) {
            line.add((start, end));
            spaces.add(w.space);
            lineW = candidate;
            continue;
          }
          lines.add(RichLine(text: textOf(line), words: line, spaces: spaces, paraEnd: false));
        } else if (wordW <= maxEm) {
          line = [(start, end)];
          spaces = [-1];
          lineW = wordW;
          continue;
        }
        if (wordW > maxEm) {
          // A single word longer than the line: break it by characters.
          var a = start;
          var chunkW = 0.0;
          var chunkEnd = start;
          for (final c in w.cps) {
            final cw = width(c);
            if (chunkW + cw > maxEm && chunkEnd > a) {
              lines.add(RichLine(text: textOf([(a, chunkEnd)]), words: [(a, chunkEnd)], spaces: const [-1], paraEnd: false));
              a = c.i;
              chunkW = cw;
            } else {
              chunkW += cw;
            }
            chunkEnd = c.i + c.n;
          }
          line = [(a, chunkEnd)];
          spaces = [-1];
          lineW = chunkW;
        } else {
          line = [(start, end)];
          spaces = [-1];
          lineW = wordW;
        }
      }
      lines.add(RichLine(text: textOf(line), words: line, spaces: spaces, paraEnd: true));
    }
    paraStart = paraEnd + 1;
  }
  while (lines.length > 1 && lines.last.text.isEmpty) {
    lines.removeLast();
  }
  return lines;
}

/// Width of a rich line in em (words plus the spaces between them).
double richLineEm(String text, RichLine line, CharEm charEm) {
  var w = 0.0;
  for (var k = 0; k < line.words.length; k++) {
    if (k > 0) w += charEm(32, line.spaces[k]);
    final (a, b) = line.words[k];
    for (final c in codePointsOf(text, a, b)) {
      w += c.cp == 13 ? 0 : charEm(c.cp, c.i);
    }
  }
  return w;
}

RichTextLayout layoutRichAt(String text, Box box, double sizePt, double lineHeight, CharEm charEm) {
  final sizeMm = sizePt * mmPerPt;
  final rich = wrapRich(text, box.w / sizeMm, charEm);
  final lineMm = sizeMm * lineHeight;
  final heightMm = rich.length * lineMm;
  return RichTextLayout(
    lines: [for (final l in rich) l.text],
    rich: rich,
    sizePt: sizePt,
    sizeMm: sizeMm,
    lineMm: lineMm,
    heightMm: heightMm,
    fits: heightMm <= box.h + 0.01,
  );
}

/// fitText for rich text: same search, same results with Courier Prime.
RichTextLayout fitRichText(String text, Box box, double minPt, double maxPt, double lineHeight, CharEm charEm, {int? maxLines}) {
  bool ok(RichTextLayout r) => r.fits && (maxLines == null || r.lines.length <= maxLines);
  final top = layoutRichAt(text, box, maxPt, lineHeight, charEm);
  if (ok(top)) return top;
  final bottom = layoutRichAt(text, box, minPt, lineHeight, charEm);
  if (!ok(bottom)) return bottom.withFits(false);
  var lo = (minPt * 4 + 0.5).floor();
  var hi = (maxPt * 4 + 0.5).floor();
  var best = bottom;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final r = layoutRichAt(text, box, mid / 4, lineHeight, charEm);
    if (ok(r)) {
      best = r;
      lo = mid + 1;
    } else {
      hi = mid - 1;
    }
  }
  return best;
}

/// A piece of a line drawn in one style, positioned in mm.
class TextRun {
  TextRun({required this.text, required this.x, required this.w, required this.bold, required this.italic, required this.underline});

  String text;
  final double x; // left edge, mm
  double w; // advance width, mm
  final bool bold;
  final bool italic;
  final bool underline;

  Map<String, Object?> toJson() => {'text': text, 'x': x, 'w': w, 'bold': bold, 'italic': italic, 'underline': underline};
}

/// Splits a laid-out line into style runs and places them (left, centre,
/// right, or justified with the last line of a paragraph left). Both
/// platforms draw exactly these runs, so print matches the screen.
List<TextRun> lineRuns(
  String text,
  RichLine line, {
  required BlockAlign align,
  required double x,
  required double w,
  required double sizeMm,
  required CharEm charEm,
  required List<Mark> marks,
  required bool baseBold,
}) {
  final em = richLineEm(text, line, charEm);
  final free = w - em * sizeMm;
  var cx = x;
  var gapExtra = 0.0;
  if (align == BlockAlign.center) {
    cx += free / 2;
  } else if (align == BlockAlign.right) {
    cx += free;
  } else if (align == BlockAlign.justify && !line.paraEnd && line.words.length > 1 && free > 0) {
    gapExtra = free / (line.words.length - 1);
  }
  final runs = <TextRun>[];
  for (var k = 0; k < line.words.length; k++) {
    final (a, b) = line.words[k];
    if (k > 0) {
      final si = line.spaces[k];
      final sw = charEm(32, si) * sizeMm + gapExtra;
      final st = styleAt(marks, si);
      if (st.underline && styleAt(marks, a).underline) {
        runs.add(TextRun(text: ' ', x: cx, w: sw, bold: baseBold || st.bold, italic: st.italic, underline: true));
      }
      cx += sw;
    }
    TextRun? run;
    for (final c in codePointsOf(text, a, b)) {
      if (c.cp == 13) continue;
      final st = styleAt(marks, c.i);
      final bold = baseBold || st.bold;
      final cw = charEm(c.cp, c.i) * sizeMm;
      final ch = String.fromCharCode(c.cp);
      if (run != null && run.bold == bold && run.italic == st.italic && run.underline == st.underline) {
        run.text += ch;
        run.w += cw;
      } else {
        run = TextRun(text: ch, x: cx, w: cw, bold: bold, italic: st.italic, underline: st.underline);
        runs.add(run);
      }
      cx += cw;
    }
  }
  return runs;
}
