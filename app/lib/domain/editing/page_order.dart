// Moving a page to another place in the zine. The covers stay put. A page
// keeps being a photo or a text page wherever it lands.

import '../core/model.dart';

/// [pages] in a new order: the page at [from] moves to [to] (1-based page
/// numbers of inner pages).
Zine movePage(Zine zine, int from, int to) {
  final last = zine.pageCount;
  if (from <= 1 || from >= last || to <= 1 || to >= last || from == to) return zine;
  final pages = List<Page>.of(zine.pages);
  final roles = [for (var p = 1; p <= last; p++) pageRole(zine, p)];
  pages.insert(to - 1, pages.removeAt(from - 1));
  roles.insert(to - 1, roles.removeAt(from - 1));
  // Same usual sides everywhere, then each page says so when it differs.
  final layout = zine.copyWith(swappedSpreads: const []);
  for (var p = 2; p < last; p++) {
    final usual = pageRoleOf(last, zine.layout, p);
    final role = roles[p - 1];
    pages[p - 1] = pages[p - 1].copyWith(kind: role, clearKind: role == usual);
  }
  // A photo across two pages stays one only while its halves still face each other.
  int now(int p) => p == from ? to : (from < p && p <= to ? p - 1 : (to <= p && p < from ? p + 1 : p));
  final spanSpreads = [
    for (final left in zine.spanSpreads ?? const <int>[])
      if (now(left).isEven && now(left + 1) == now(left) + 1) now(left),
  ];
  return layout.copyWith(pages: pages, spanSpreads: spanSpreads);
}
