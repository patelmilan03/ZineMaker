import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/rich_text.dart';
import 'package:zinemaker/domain/core/textfit.dart';

import 'support/fixtures.dart';

List<Mark> marksFrom(Object? list) => [for (final m in (list as List? ?? const [])) Mark.fromJson((m as Map).cast<String, dynamic>())];

CharEm measureFrom(Object? spec) {
  final m = (spec as Map).cast<String, dynamic>();
  return styledCharEm(FontId.parse(m['font'] as String)!, m['baseBold'] as bool, marksFrom(m['marks']));
}

RichLine lineFrom(Object? json) {
  final m = (json as Map).cast<String, dynamic>();
  return RichLine(
    text: m['text'] as String,
    words: [for (final w in m['words'] as List) ((w as List)[0] as int, w[1] as int)],
    spaces: [for (final s in m['spaces'] as List) s as int],
    paraEnd: m['paraEnd'] as bool,
  );
}

void main() {
  runFixtureFile('richtext.json', (c) {
    final i = c.input;
    Box box() => Box.fromJson((i['box'] as Map).cast<String, dynamic>());
    double d(String k) => (i[k] as num).toDouble();
    return toPlain(switch (c.fn) {
      'fontCharEmList' => [
          for (final cp in i['codePoints'] as List) fontCharEm(FontId.parse(i['font'] as String)!, i['bold'] as bool, cp as int),
        ],
      'wrapRich' => wrapRich(i['text'] as String, d('maxEm'), measureFrom(i['measure'])),
      'wrapRichLines' => [for (final l in wrapRich(i['text'] as String, d('maxEm'), measureFrom(i['measure']))) l.text],
      'layoutRichAt' => layoutRichAt(i['text'] as String, box(), d('sizePt'), d('lineHeight'), measureFrom(i['measure'])),
      'fitRichText' => fitRichText(i['text'] as String, box(), d('minPt'), d('maxPt'), d('lineHeight'), measureFrom(i['measure']),
          maxLines: i['maxLines'] as int?),
      'lineRuns' => lineRuns(
          i['text'] as String,
          lineFrom(i['line']),
          align: BlockAlign.parse(i['align'] as String)!,
          x: d('x'),
          w: d('w'),
          sizeMm: d('sizeMm'),
          charEm: measureFrom(i['measure']),
          marks: marksFrom((i['measure'] as Map)['marks']),
          baseBold: i['baseBold'] as bool,
        ),
      'toggleMark' => toggleMark(i['text'] as String, marksFrom(i['marks']), i['start'] as int, i['end'] as int, MarkFlag.parse(i['flag'] as String)),
      'rebaseMarks' => rebaseMarks(i['before'] as String, i['after'] as String, marksFrom(i['marks'])),
      'normalizeMarks' => normalizeMarks(i['text'] as String, marksFrom(i['marks'])),
      'cleanTextStyle' => cleanTextStyle(TextBlockStyle.fromJson((i['style'] as Map).cast<String, dynamic>()))?.toJson(),
      _ => unknownFn(c),
    });
  });
}
