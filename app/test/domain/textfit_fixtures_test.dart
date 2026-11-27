import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/textfit.dart';

import 'support/fixtures.dart';

MeasureEm measureFrom(Object? name) => switch (name) {
      'courierPrime' => courierMeasureEm,
      _ => throw UnsupportedError('Unknown measure $name'),
    };

void main() {
  runFixtureFile('textfit.json', (c) {
    final i = c.input;
    Box box() => Box.fromJson((i['box'] as Map).cast<String, dynamic>());
    double d(String k) => (i[k] as num).toDouble();
    return toPlain(switch (c.fn) {
      'courierMeasureEm' => courierMeasureEm(i['text'] as String),
      'wrapText' => wrapText(i['text'] as String, d('maxEm'), measureFrom(i['measure'])),
      'layoutAt' => layoutAt(i['text'] as String, box(), d('sizePt'), d('lineHeight'), measureFrom(i['measure'])),
      'fitText' => fitText(
          i['text'] as String,
          box(),
          d('minPt'),
          d('maxPt'),
          d('lineHeight'),
          measureFrom(i['measure']),
          maxLines: i['maxLines'] as int?,
        ),
      _ => unknownFn(c),
    });
  });
}
