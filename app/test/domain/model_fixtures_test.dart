import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';

import 'support/fixtures.dart';

Zine zineFrom(Object? json) => Zine.fromJson((json as Map).cast<String, dynamic>());

ModelDeps depsFrom(Map<String, dynamic> i) => ModelDeps(now: () => i['now'] as int, newId: () => i['id'] as String);

void main() {
  runFixtureFile('model.json', (c) {
    final i = c.input;
    List<int> pageNumbers() => (i['pageNumbers'] as List).cast<int>();
    return toPlain(switch (c.fn) {
      'newPage' => newPage(),
      'newPhoto' => newPhoto(i['imageId'] as String),
      'createZine' => createZine(CreateZineOptions.fromJson((i['options'] as Map).cast<String, dynamic>()), depsFrom(i)),
      'pageRole' => () {
          final z = (i['zine'] as Map).cast<String, dynamic>();
          final layout = ZineLayout.parse(z['layout'] as String);
          return [for (final p in pageNumbers()) pageRoleOf(z['pageCount'] as int, layout, p)];
        }(),
      'swapLayout' => swapLayout(zineFrom(i['zine'])),
      'duplicateZine' => duplicateZine(zineFrom(i['zine']), (i['imageIdMap'] as Map).cast<String, String>(), depsFrom(i)),
      'filledPageCount' => filledPageCount(zineFrom(i['zine'])),
      'imageIdsOf' => imageIdsOf(zineFrom(i['zine'])),
      'changeFormat' =>
        changeFormat(zineFrom(i['zine']), ZineFormat.parse(i['format'] as String), i['pageCount'] as int),
      'pageHasContent' => pageHasContent(zineFrom(i['zine']), i['pageNumber'] as int),
      'withPaper' => withPaper(zineFrom(i['zine']), Paper.parse(i['paper'] as String)),
      'pageBackground' => () {
          final z = zineFrom(i['zine']);
          return [for (final p in pageNumbers()) pageBackground(z, p)];
        }(),
      'zineBackground' => zineBackground(zineFrom(i['zine'])),
      'hasPageOverrides' => hasPageOverrides(zineFrom(i['zine'])),
      'formatLabel' => () {
          final z = (i['zine'] as Map).cast<String, dynamic>();
          return formatLabel(ZineFormat.parse(z['format'] as String), Paper.parse(z['paper'] as String));
        }(),
      'backgroundSummary' => backgroundSummary(
          i['bg'] == null ? null : BackgroundSettings.fromJson((i['bg'] as Map).cast<String, dynamic>()),
        ),
      _ => unknownFn(c),
    });
  });
}
