import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/model.dart';

void main() {
  test('full-bleed photo and cover boxes cover the whole page; text pages keep margins', () {
    const w = 105.0, h = 148.0;
    final photo = pageBoxes(PageRole.photo, w, h, fullBleed: true).photo!;
    expect([photo.x, photo.y, photo.w, photo.h], [0, 0, w, h]);
    final cover = pageBoxes(PageRole.cover, w, h, fullBleed: true);
    expect([cover.photo!.x, cover.photo!.y, cover.photo!.w, cover.photo!.h], [0, 0, w, h]);
    final m = pageMargin(w);
    expect(cover.title!.x, m);
    expect(cover.title!.y + cover.title!.h, closeTo(h - m, 1e-9));
    expect(pageBoxes(PageRole.text, w, h, fullBleed: true).toJson(), pageBoxes(PageRole.text, w, h).toJson());
    expect(pageBoxes(PageRole.photo, w, h).photo!.x, greaterThan(0));
  });

  test('turning full-bleed on resets Fit photos to Fill; off clears the title style', () {
    var z = createZine(const CreateZineOptions(format: ZineFormat.booklet, pageCount: 8, paper: Paper.a4, name: 'T'));
    final pages = [...z.pages];
    pages[1] = pages[1].copyWith(photo: newPhoto('a').copyWith(mode: PhotoMode.fit, panX: 0.2));
    z = z.copyWith(pages: pages);
    final on = z.withFullBleed(true);
    expect(on.isFullBleed, true);
    expect(on.pages[1].photo!.mode, PhotoMode.fill);
    expect(on.pages[1].photo!.panX, 0);
    expect(z.pages[1].photo!.mode, PhotoMode.fit);
    final off = on.copyWith(titleStyle: TitleStyle.white).withFullBleed(false);
    expect(off.isFullBleed, false);
    expect(off.titleStyle, isNull);
    expect(off.titleStyleOrDefault, TitleStyle.outline);
    final back = Zine.fromJson(on.copyWith(titleStyle: TitleStyle.none).toJson());
    expect(back.isFullBleed, true);
    expect(back.titleStyle, TitleStyle.none);
  });
}
