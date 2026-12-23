import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/editing/page_order.dart';

void main() {
  final blank = createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4, name: 'Order'));
  // Every page carries its own old number.
  final zine = blank.copyWith(pages: [for (final (i, p) in blank.pages.indexed) p.copyWith(caption: 'p${i + 1}')]);
  List<String> order(Zine z) => [for (final p in z.pages) p.caption];
  List<PageRole> roles(Zine z) => [for (var p = 1; p <= z.pageCount; p++) pageRole(z, p)];

  test('a page moves and keeps what it holds', () {
    final moved = movePage(zine, 2, 5);
    expect(order(moved), ['p1', 'p3', 'p4', 'p5', 'p2', 'p6', 'p7', 'p8']);
    final before = {for (final (i, r) in roles(zine).indexed) 'p${i + 1}': r};
    expect(roles(moved), [for (final name in order(moved)) before[name]]);
  });

  test('moving back gives the same zine', () {
    expect(movePage(movePage(zine, 2, 5), 5, 2).toJson(), zine.toJson());
  });

  test('spreads that were swapped keep their sides', () {
    final swapped = swapSpread(zine, 4);
    final before = {for (final (i, r) in roles(swapped).indexed) swapped.pages[i].caption: r};
    final moved = movePage(swapped, 7, 2);
    expect(roles(moved), [for (final name in order(moved)) before[name]]);
  });

  test('the covers stay put', () {
    for (final (a, b) in [(1, 3), (3, 1), (8, 3), (3, 8), (4, 4)]) {
      expect(identical(movePage(zine, a, b), zine), isTrue);
    }
  });
}
