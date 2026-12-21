// Rich text for text blocks. Dart port of web/src/core/richtext.ts:
// alignment and font per block, bold / italic / underline per character range
// ("marks"). The words stay plain strings; marks are UTF-16 offsets into them.

import 'charset.dart';
import 'config.dart';
import 'font_metrics.dart';

enum TextPart {
  title('title'),
  caption('caption'),
  body('body'),
  backText('backText');

  const TextPart(this.key);
  final String key;
}

enum MarkFlag {
  bold(1),
  italic(2),
  underline(4);

  const MarkFlag(this.bit);
  final int bit;

  static MarkFlag parse(String key) => values.firstWhere((v) => v.name == key);
}

/// Characters [start, end) carry every flag that is true.
class Mark {
  const Mark(this.start, this.end, {this.bold = false, this.italic = false, this.underline = false});

  factory Mark.fromJson(Map<String, dynamic> json) => Mark(
        json['start'] as int,
        json['end'] as int,
        bold: json['bold'] == true,
        italic: json['italic'] == true,
        underline: json['underline'] == true,
      );

  final int start;
  final int end;
  final bool bold;
  final bool italic;
  final bool underline;

  int get bits => (bold ? 1 : 0) | (italic ? 2 : 0) | (underline ? 4 : 0);

  Map<String, Object?> toJson() => {
        'start': start,
        'end': end,
        if (bold) 'bold': true,
        if (italic) 'italic': true,
        if (underline) 'underline': true,
      };

  @override
  bool operator ==(Object other) =>
      other is Mark && other.start == start && other.end == end && other.bits == bits;

  @override
  int get hashCode => Object.hash(start, end, bits);
}

class CharStyle {
  const CharStyle({this.bold = false, this.italic = false, this.underline = false});
  final bool bold;
  final bool italic;
  final bool underline;
}

/// Stored on a page only when something differs from the default.
class TextBlockStyle {
  const TextBlockStyle({this.align, this.font, this.marks = const {}});

  factory TextBlockStyle.fromJson(Map<String, dynamic> json) => TextBlockStyle(
        align: BlockAlign.parse(json['align'] as String?),
        font: FontId.parse(json['font'] as String?),
        marks: {
          for (final f in TextPart.values)
            if ((json['marks'] as Map?)?[f.key] != null)
              f: [for (final m in (json['marks'] as Map)[f.key] as List) Mark.fromJson((m as Map).cast<String, dynamic>())],
        },
      );

  final BlockAlign? align; // null = the block's usual alignment
  final FontId? font; // null = defaultFont
  final Map<TextPart, List<Mark>> marks;

  List<Mark> marksFor(TextPart f) => marks[f] ?? const [];

  Map<String, Object?> toJson() => {
        if (align != null) 'align': align!.key,
        if (font != null) 'font': font!.key,
        if (marks.isNotEmpty)
          'marks': {
            for (final f in TextPart.values)
              if (marks[f] != null) f.key: [for (final m in marks[f]!) m.toJson()],
          },
      };
}

List<int> _flagsOf(int length, List<Mark>? marks) {
  final f = List<int>.filled(length, 0);
  for (final m in marks ?? const <Mark>[]) {
    final bits = m.bits;
    final end = m.end < length ? m.end : length;
    for (var i = m.start < 0 ? 0 : m.start; i < end; i++) {
      f[i] |= bits;
    }
  }
  return f;
}

List<Mark> _marksOf(List<int> flags) {
  final out = <Mark>[];
  var i = 0;
  while (i < flags.length) {
    final bits = flags[i];
    var j = i + 1;
    while (j < flags.length && flags[j] == bits) {
      j++;
    }
    if (bits != 0) out.add(Mark(i, j, bold: bits & 1 != 0, italic: bits & 2 != 0, underline: bits & 4 != 0));
    i = j;
  }
  return out;
}

/// Marks clipped to the text and normalised.
List<Mark> normalizeMarks(String text, List<Mark>? marks) => _marksOf(_flagsOf(text.length, marks));

const _plain = CharStyle();

/// Style of the UTF-16 unit at [index].
CharStyle styleAt(List<Mark>? marks, int index) {
  for (final m in marks ?? const <Mark>[]) {
    if (index >= m.start && index < m.end) return CharStyle(bold: m.bold, italic: m.italic, underline: m.underline);
  }
  return _plain;
}

bool _isWordChar(int c) => c != 0x20 && c != 0x0a && c != 0x0d && c != 0x09;

/// The word around a caret (start == end) or the selection itself.
(int, int) wordRange(String text, int start, int end) {
  if (start != end) return (start < end ? start : end, start < end ? end : start);
  var a = start, b = start;
  while (a > 0 && _isWordChar(text.codeUnitAt(a - 1))) {
    a--;
  }
  while (b < text.length && _isWordChar(text.codeUnitAt(b))) {
    b++;
  }
  return (a, b);
}

/// True if every character in [start, end) (or the caret's word) has [flag].
bool hasMark(String text, List<Mark>? marks, int start, int end, MarkFlag flag) {
  final (a, b) = wordRange(text, start, end);
  if (a >= b) return false;
  final f = _flagsOf(text.length, marks);
  for (var i = a; i < b; i++) {
    if (f[i] & flag.bit == 0) return false;
  }
  return true;
}

/// Turn [flag] on for the selection (or the caret's word), or off when every
/// character there already has it.
List<Mark> toggleMark(String text, List<Mark>? marks, int start, int end, MarkFlag flag) {
  final (a, b) = wordRange(text, start, end);
  final f = _flagsOf(text.length, marks);
  if (a >= b) return _marksOf(f);
  final on = !hasMark(text, marks, a, b, flag);
  for (var i = a; i < b; i++) {
    f[i] = on ? f[i] | flag.bit : f[i] & ~flag.bit;
  }
  return _marksOf(f);
}

/// Carry marks across an edit: the unchanged start and end keep their
/// styles, typed characters take the style of the character just before.
List<Mark> rebaseMarks(String before, String after, List<Mark>? marks) {
  if (marks == null || marks.isEmpty) return const [];
  final old = _flagsOf(before.length, marks);
  var p = 0;
  final max = before.length < after.length ? before.length : after.length;
  while (p < max && before.codeUnitAt(p) == after.codeUnitAt(p)) {
    p++;
  }
  var s = 0;
  while (s < max - p && before.codeUnitAt(before.length - 1 - s) == after.codeUnitAt(after.length - 1 - s)) {
    s++;
  }
  final inserted = after.length - p - s;
  final carry = p > 0 ? old[p - 1] : 0;
  return _marksOf([
    for (var i = 0; i < p; i++) old[i],
    for (var i = 0; i < inserted; i++) carry,
    for (var i = before.length - s; i < before.length; i++) old[i],
  ]);
}

/// A style with empty parts dropped; null when nothing is left.
TextBlockStyle? cleanTextStyle(TextBlockStyle? style) {
  if (style == null) return null;
  final font = style.font == defaultFont ? null : style.font;
  final marks = {
    for (final f in TextPart.values)
      if (style.marks[f] != null && style.marks[f]!.isNotEmpty) f: style.marks[f]!,
  };
  if (style.align == null && font == null && marks.isEmpty) return null;
  return TextBlockStyle(align: style.align, font: font, marks: marks);
}

/// Replace one field's marks, dropping empties.
TextBlockStyle? withMarks(TextBlockStyle? style, TextPart field, List<Mark> marks) =>
    cleanTextStyle(TextBlockStyle(align: style?.align, font: style?.font, marks: {...?style?.marks, field: marks}));

FontId fontOf(TextBlockStyle? style) => style?.font ?? defaultFont;

// ---------------------------------------------------------------- measuring

final Map<int, int> _index = () {
  final m = <int, int>{};
  var n = 0;
  for (final (a, b) in printableRanges) {
    for (var c = a; c <= b; c++) {
      m[c] = n++;
    }
  }
  return m;
}();
final int _question = _index[0x3f]!;

/// Advance of one code point in em, from the font's own advance table.
/// Characters outside the printable set measure like "?".
double fontCharEm(FontId font, bool bold, int codePoint) {
  final a = fontAdvances[font.key]!;
  final i = _index[codePoint] ?? _question;
  return (bold ? a.bold : a.regular)[i] / a.upm;
}

/// Measures a code point at a UTF-16 offset of the block's text (em).
typedef CharEm = double Function(int codePoint, int index);

/// Measure for a block: its font, its base weight (titles are bold) and its marks.
CharEm styledCharEm(FontId font, bool baseBold, List<Mark>? marks) {
  if (marks == null || marks.isEmpty) return (cp, _) => fontCharEm(font, baseBold, cp);
  // A bold mark flips the base weight, so it can lighten a title.
  return (cp, i) => fontCharEm(font, baseBold != styleAt(marks, i).bold, cp);
}
