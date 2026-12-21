import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart' show PageRole;
import 'package:zinemaker/domain/core/model.dart';

void main() {
  Zine zine([int pages = 8]) => createZine(CreateZineOptions(format: ZineFormat.booklet, pageCount: pages, paper: Paper.a4, name: 'T'));

  test('flips one spread only and survives a save and load', () {
    final z = swapSpread(zine(), 3);
    expect([for (final p in [2, 3, 4, 5]) pageRole(z, p)], [PageRole.text, PageRole.photo, PageRole.photo, PageRole.text]);
    expect(Zine.fromJson(z.toJson()).swappedSpreads, [2]);
    expect(partnerPage(z, 2), 3);
    expect(swapSpread(z, 2).swappedSpreads, isNull);
  });

  test('composes with the zine-wide swap, leaves covers alone, and is dropped with its pages', () {
    final z = swapLayout(swapSpread(zine(), 2));
    expect([for (final p in [2, 3, 4, 5]) pageRole(z, p)], [PageRole.photo, PageRole.text, PageRole.text, PageRole.photo]);
    expect(swapSpread(z, 1), same(z));
    expect(changeFormat(swapSpread(zine(12), 10), ZineFormat.mini, 8).zine.swappedSpreads, isNull);
  });
}
