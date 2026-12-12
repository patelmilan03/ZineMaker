import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/items.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';

void main() {
  test('a dragged box snaps to the centre only when close, one axis at a time', () {
    const box = (x: 0.152, y: 0.1, w: 0.7, h: 0.2);
    final near = snapToCentre(box, 0.02, 0.02);
    expect([near.vertical, near.horizontal], [true, false]);
    expect(near.frac.x, closeTo(0.15, 1e-9));
    expect(near.frac.y, 0.1);
    final far = snapToCentre((x: 0.2, y: 0.1, w: 0.7, h: 0.2), 0.02, 0.02);
    expect([far.vertical, far.horizontal], [false, false]);
  });

  const photo = Photo(imageId: 'i1', mode: PhotoMode.fill, zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0);
  const item = PageItem(id: 'a', kind: ItemKind.photo, x: 0.1, y: 0.2, w: 0.5, h: 0.3, rotation: 90, photo: photo);

  test('items survive JSON, count as content and keep their photos on copy', () {
    var zine = createZine(const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: Paper.a4));
    final pages = [...zine.pages];
    pages[2] = pages[2].copyWith(items: [item, const PageItem(id: 'b', kind: ItemKind.text, x: 0, y: 0, w: 1, h: 1, text: 'hi')]);
    zine = zine.copyWith(pages: pages);
    final back = Zine.fromJson(zine.toJson());
    expect(back.pages[2].items.map((i) => i.toJson()), pages[2].items.map((i) => i.toJson()));
    expect(imageIdsOf(back), ['i1']);
    expect(pageHasContent(back, 3), isTrue);
    expect(duplicateZine(back, {'i1': 'i2'}).pages[2].items.first.photo!.imageId, 'i2');
  });

  test('slots stay inside the page; quarter turns swap the content box', () {
    for (final s in ItemSlot.values) {
      final f = slotFrac(s, 74, 105);
      expect(f.x > 0 && f.y > 0 && f.x + f.w < 1 && f.y + f.h < 1, isTrue);
    }
    final b = contentBox(item, 100, 200);
    expect([b.w, b.h], [60, 50]);
  });
}
