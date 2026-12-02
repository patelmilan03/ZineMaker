import 'package:zinemaker/domain/core/config.dart' show TextSize;
import 'package:zinemaker/domain/core/layout.dart';

import 'support/fixtures.dart';

Box boxFrom(Object? json) => Box.fromJson((json as Map).cast<String, dynamic>());

void main() {
  runFixtureFile('layout.json', (c) {
    final i = c.input;
    double w() => (i['pageWmm'] as num).toDouble();
    return toPlain(switch (c.fn) {
      'constant' => switch (i['name']) {
          'MM_PER_PT' => mmPerPt,
          'PT_PER_MM' => ptPerMm,
          _ => unknownFn(c),
        },
      'pageMargin' => pageMargin(w()),
      'captionSizePt' => captionSizePt(w()),
      'fullTextRangePt' => fullTextRangePt(w(), TextSize.parse(i['size'] as String?)),
      'titleRangePt' => titleRangePt(w()),
      'backSizePt' => backSizePt(w()),
      'pageBoxes' => pageBoxes(PageRole.parse(i['role'] as String), w(), (i['pageHmm'] as num).toDouble()),
      'fitInnerBox' => fitInnerBox(boxFrom(i['slot'])),
      _ => unknownFn(c),
    });
  });

  runFixtureFile('photo.json', (c) {
    final i = c.input;
    return toPlain(switch (c.fn) {
      'resolvePhoto' => resolvePhoto(
          boxFrom(i['slot']),
          PhotoInput.fromJson((i['photo'] as Map).cast<String, dynamic>()),
          (i['imgW'] as num).toDouble(),
          (i['imgH'] as num).toDouble(),
        ),
      'dpiStatus' => dpiStatus((i['dpi'] as num).toDouble()),
      _ => unknownFn(c),
    });
  });
}
