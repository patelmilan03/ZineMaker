import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/items.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/core/rich_text.dart';
import 'package:zinemaker/domain/print/print_units.dart';
import 'package:zinemaker/domain/print/zip.dart';

Zine _zine() => createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4));

void main() {
  test('the last page can be a photo page and switch back', () {
    final photo = setPageKind(_zine(), 8, PageRole.photo);
    expect(pageRole(photo, 8), PageRole.photo);
    final back = setPageKind(photo, 8, PageRole.back);
    expect(pageRole(back, 8), PageRole.back);
    expect(back.pages[7].kind, isNull);
  });

  test('a page keeps its own margins choice until the whole zine is set', () {
    var zine = _zine().withPageBleed(3, true);
    expect([zine.pageFullBleed(3), zine.pageFullBleed(5)], [true, false]);
    expect(Zine.fromJson(zine.toJson()).pageFullBleed(3), isTrue);
    zine = zine.withFullBleed(false);
    expect(zine.pages[2].bleed, isNull);
  });

  test('a bold mark lightens a bold title', () {
    final marks = [const Mark(0, 1, bold: true)];
    final em = styledCharEm(FontId.sans, true, marks);
    expect(em(0x57, 0), styledCharEm(FontId.sans, false, const [])(0x57, 0));
    expect(em(0x57, 1), styledCharEm(FontId.sans, true, const [])(0x57, 1));
  });

  test('item font, colour and edge choice survive JSON; inside stops at the edge', () {
    const item = PageItem(id: 'a', kind: ItemKind.text, x: 0.1, y: 0.1, w: 0.5, h: 0.2, font: FontId.serif, color: ItemColor.red, unbound: true);
    final back = PageItem.fromJson(item.toJson().cast<String, dynamic>());
    expect([back.font, back.color, back.unbound], [FontId.serif, ItemColor.red, true]);
    const plain = PageItem(id: 'b', kind: ItemKind.text, x: 0, y: 0, w: 1, h: 1);
    expect(plain.toJson().keys, isNot(anyElement(isIn(['font', 'color', 'unbound']))));
    expect(moveFrac(item.frac, 2, 2, inside: true), (x: 0.5, y: 0.8, w: 0.5, h: 0.2));
    expect(resizeFrac(item.frac, 2, 2, inside: true), (x: 0.1, y: 0.1, w: 0.9, h: 0.9));
  });

  test('page pictures zip: checksum, entry count and name', () {
    expect(crc32(utf8.encode('123456789')), 0xcbf43926);
    final zip = zipStore([(name: 'page-1.jpg', bytes: Uint8List.fromList([1, 2, 3]))]);
    final end = ByteData.sublistView(zip, zip.length - 22);
    expect(end.getUint32(0, Endian.little), 0x06054b50);
    expect(end.getUint16(10, Endian.little), 1);
    expect(imagesFilename('My Zine', Paper.a4, 'jpeg', zipped: false), 'my-zine-a4.jpg');
    expect(imagesFilename('My Zine', Paper.a4, 'png', zipped: true), 'my-zine-a4-png.zip');
  });
}
