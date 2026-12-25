// Photo layouts, one photo across two pages, stickers and drawing (#230).
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/decor.dart';
import 'package:zinemaker/domain/core/items.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/looks.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/editing/page_order.dart';

Zine _zine([Map<int, Page Function(Page)> pages = const {}]) {
  final z = createZine(
    const CreateZineOptions(format: ZineFormat.booklet, pageCount: 8, paper: Paper.a4, name: 'Styles'),
    ModelDeps(now: () => 1, newId: () => 'z'),
  );
  return z.copyWith(pages: [for (final (i, p) in z.pages.indexed) pages[i + 1]?.call(p) ?? p]);
}

List<String?> _shown(Zine z, int p) => [z.pages[p - 1].photo?.imageId, for (final it in companionsOf(z.pages[p - 1])) it.photo?.imageId];

void main() {
  test('a page keeps every photo while its style changes', () {
    var z = setPageStyle(_zine({2: (p) => p.copyWith(photo: newPhoto('a'))}), 2, PageStyle.four);
    expect(_shown(z, 2), ['a', null, null, null]);
    final items = z.pages[1].items;
    z = z.copyWith(pages: [
      for (final (i, p) in z.pages.indexed)
        i == 1 ? p.copyWith(items: [for (final (n, it) in items.indexed) it.copyWith(photo: newPhoto('bcd'[n]))]) : p,
    ]);
    z = setPageStyle(z, 2, PageStyle.stacked);
    expect(_shown(z, 2), ['a', 'b']);
    expect(z.pages[1].items.where((it) => it.parked), hasLength(2));
    expect(itemAt(z.pages[1].items, 0.75, 0.25), isNull); // parked photos can't be tapped
    z = setPageStyle(z, 2, PageStyle.words);
    expect((pageRole(z, 2), pageStyleOf(z, 2)), (PageRole.text, PageStyle.words));
    z = Zine.fromJson(z.toJson());
    z = setPageStyle(z, 2, PageStyle.four);
    expect(_shown(z, 2), ['a', 'b', 'c', 'd']);
    expect(z.pages[1].items.any((it) => it.parked), isFalse);
  });

  test('every style reads back as itself, and only inner pages have one', () {
    for (final style in PageStyle.values) {
      expect(pageStyleOf(setPageStyle(_zine(), 3, style), 3), style);
    }
    final z = _zine();
    expect(identical(setPageStyle(z, 1, PageStyle.four), z), isTrue);
    expect(identical(setPageStyle(z, 8, PageStyle.across), z), isTrue);
  });

  test('both pages of a photo across them show the same photo and edges', () {
    var z = setPageStyle(_zine({3: (p) => p.copyWith(photo: newPhoto('a'))}), 2, PageStyle.across);
    expect((isSpanSpread(z, 2), isSpanSpread(z, 3)), (true, true));
    expect(z.pages[1].photo!.imageId, 'a');
    z = syncSpan(z.withPageBleed(3, true), 3);
    expect(z.pageFullBleed(2), isTrue);
    final size = zinePageSize(z);
    final left = boxesOf(z, 2).photo!, right = boxesOf(z, 3).photo!;
    expect((left.w, right.x), (size.widthMm * 2, -size.widthMm));
  });

  test('a photo across two pages stays across when other pages move', () {
    final z = setPageStyle(_zine({4: (p) => p.copyWith(photo: newPhoto('a'))}), 4, PageStyle.across);
    final moved = movePage(z, 2, 7);
    for (final left in moved.spanSpreads ?? const <int>[]) {
      expect(moved.pages[left - 1].photo?.imageId, moved.pages[left].photo?.imageId);
    }
  });

  test('stickers move, resize and turn, and keep their centre on the page', () {
    final s = newSticker('star', 's', 0, 0.7);
    final big = pinchSticker(s, 100, 200);
    expect(big.w, stickerMaxW);
    expect(big.h / big.w, closeTo(s.h / s.w, 1e-9));
    expect(big.rotation, -160);
    expect(big.x + big.w / 2, closeTo(s.x + s.w / 2, 1e-9));
    final far = moveSticker(s, 5, -5);
    expect((far.x + far.w / 2, far.y + far.h / 2), (1.0, 0.0));
  });

  test('a tap finds the top sticker, and goes through a frame', () {
    Sticker at(String kind, String id) => Sticker(id: id, kind: kind, x: 0.2, y: 0.2, w: 0.6, h: 0.6);
    final both = [at('square', 'below'), at('frame', 'frame')];
    expect(stickerAt(both, 0.5, 0.5, 1)!.id, 'below');
    expect(stickerAt(both, 0.21, 0.5, 1)!.id, 'frame');
    expect(stickerAt([both.last], 0.5, 0.5, 1, solid: true)!.id, 'frame');
    expect(stickerAt(both, 0.05, 0.5, 1), isNull);
    // Turned a quarter, a long thin one is hit along its new direction.
    const line = Sticker(id: 'l', kind: 'line', x: 0.1, y: 0.45, w: 0.8, h: 0.1, rotation: 90);
    expect(stickerAt([line], 0.5, 0.8, 1), line);
    expect(stickerAt([line], 0.8, 0.5, 1), isNull);
  });

  test('the eraser takes whole lines, also between their points', () {
    const across = Stroke(tool: StrokeTool.pen, color: '#141614', width: 0.01, points: [0.1, 0.5, 0.9, 0.5]);
    const dot = Stroke(tool: StrokeTool.pen, color: '#141614', width: 0.01, points: [0.5, 0.9]);
    final all = [across, dot];
    expect(eraseAt(all, 0.5, 0.52, 1), [dot]);
    expect(identical(eraseAt(all, 0.5, 0.7, 1), all), isTrue);
  });

  test('a look is part of what makes a picture, and unused settings are not', () {
    final plain = newPhoto('a');
    expect(plain.pictureKey, 'a');
    final bw = plain.copyWith(look: const LookSettings(look: PhotoLook.bw, dot: 0.8, inks: 2));
    expect(bw.pictureKey, plain.copyWith(look: const LookSettings(look: PhotoLook.bw)).pictureKey);
    expect(Photo.fromJson(bw.toJson()).look.dot, 0.8);
  });
}
