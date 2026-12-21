import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart' show PageRole;
import 'package:zinemaker/domain/core/model.dart';

void main() {
  Zine zine() => createZine(const CreateZineOptions(format: ZineFormat.booklet, pageCount: 8, paper: Paper.a4, name: 'T'));
  List<PageRole> roles(Zine z) => [for (final p in [2, 3, 4, 5]) pageRole(z, p)];

  test('sets one inner page either way and survives a save and load', () {
    final both = setPageKind(zine(), 3, PageRole.photo);
    expect(roles(both), [PageRole.photo, PageRole.photo, PageRole.photo, PageRole.text]);
    expect(Zine.fromJson(both.toJson()).pages[2].kind, PageRole.photo);
    final back = setPageKind(both, 3, PageRole.text);
    expect(back.pages[2].kind, isNull);
    expect(roles(back), [PageRole.photo, PageRole.text, PageRole.photo, PageRole.text]);
  });

  test('leaves the front cover alone; the back cover only takes a photo', () {
    final z = zine();
    expect(setPageKind(z, 1, PageRole.text), same(z));
    expect(setPageKind(z, 8, PageRole.text), same(z));
    expect(pageRole(setPageKind(z, 8, PageRole.photo), 8), PageRole.photo);
  });
}
