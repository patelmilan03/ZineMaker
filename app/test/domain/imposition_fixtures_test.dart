import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/imposition.dart';

import 'support/fixtures.dart';

void main() {
  runFixtureFile('imposition.json', (c) {
    final i = c.input;
    ZineFormat format() => ZineFormat.parse(i['format'] as String);
    Paper paper() => Paper.parse(i['paper'] as String);
    int count() => parsePageCount(i['pageCount'] as num);
    return toPlain(switch (c.fn) {
      'sheetSize' => sheetSize(paper()),
      'pageSize' => pageSize(format(), paper()),
      'impose' => impose(format(), count(), paper()),
      'sheetCount' => sheetCount(format(), count()),
      'readingSpreads' => readingSpreads(count()),
      'leaves' => leaves(count()),
      'printInstructions' => printInstructions(format()),
      _ => unknownFn(c),
    });
  });
}
