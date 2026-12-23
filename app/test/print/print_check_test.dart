import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/print/print_check.dart';

void main() {
  final blank = createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4, name: 'Check'));
  List<(PrintIssueKind, int, int)> check(Zine z, {double px = 3000, bool Function(int)? fits}) => [
        for (final i in checkZine(z, sizeOf: (_) => (w: px, h: px * 1.4), fits: fits ?? (_) => true)) (i.kind, i.page, i.lastPage),
      ];
  final full = photoTemplate(blank);
  final photos = full.copyWith(pages: [for (final p in full.pages) p.copyWith(photo: newPhoto('i1'))]);

  test('a zine full of large photos is ready', () => expect(check(photos), isEmpty));

  test('empty pages in a row are one line, the cover its own', () {
    // A blank back cover is a choice, not a gap.
    expect(check(blank), [(PrintIssueKind.empty, 1, 1), (PrintIssueKind.empty, 2, 7)]);
  });

  test('small photos print soft', () {
    expect(check(photos, px: 200).map((i) => i.$1).toSet(), {PrintIssueKind.soft});
    expect(check(photos, px: 200), hasLength(8));
  });

  test('words that do not fit are named', () {
    expect(check(photos, fits: (p) => p != 3), [(PrintIssueKind.long, 3, 3)]);
  });

  test('a page set to Nothing is not called empty', () {
    final pages = List.of(photos.pages)..[2] = newPage().copyWith(kind: PageRole.text, textMode: TextMode.blank);
    expect(check(photos.copyWith(pages: pages)), isEmpty);
  });
}
