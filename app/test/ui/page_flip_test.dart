// The preview's page follows the finger: holds, falls back, flicks, is caught.

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart' show PageRole;
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/platform/images/preview_cache.dart';
import 'package:zinemaker/ui/preview/widgets/page_flip.dart';

const _right = Offset(380, 350), _left = Offset(30, 350);

void main() {
  final key = GlobalKey<PageFlipBookState>();
  late PreviewCache previews;
  late int turned;
  double at() => key.currentState!.t;

  Zine zine({int pages = 8, bool photos = false}) {
    final z = createZine(CreateZineOptions(format: pages == 8 ? ZineFormat.mini : ZineFormat.booklet, pageCount: pages, paper: Paper.a4, name: 'Flip'));
    if (!photos) return z;
    return z.copyWith(pages: [for (final (i, p) in z.pages.indexed) p.copyWith(photo: newPhoto('i${i + 1}'), kind: i == 0 ? null : PageRole.photo, bleed: true)]);
  }

  Future<void> show(WidgetTester t, {Zine? z, int initial = 1, bool still = false, PreviewCache? cache}) async {
    t.view.physicalSize = const Size(412, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    previews = cache ?? PreviewCache((_) async => null);
    turned = initial;
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: const Size(412, 700), disableAnimations: still),
        child: PageFlipBook(key: key, zine: z ?? zine(), previews: previews, initial: initial, onTurned: (n) => turned = n),
      ),
    ));
  }

  /// A finger down and past the slop, where a drag begins.
  Future<TestGesture> grab(WidgetTester t, Offset from, double dir) async {
    final g = await t.startGesture(from);
    await g.moveBy(Offset(20 * dir, 0));
    return g;
  }

  testWidgets('a held page stays halfway, comes down again, then finishes', (t) async {
    await show(t);
    final g = await grab(t, _right, -1);
    await g.moveBy(const Offset(-200, 0));
    await t.pump();
    final held = at();
    expect(held, inExclusiveRange(1.3, 2.0));
    await t.pump(const Duration(seconds: 3));
    expect(at(), held);
    await g.moveBy(const Offset(60, 0));
    await t.pump();
    expect(at(), lessThan(held));
    expect(turned, 1); // not decided yet
    await t.pump(const Duration(seconds: 1));
    await g.up();
    expect(turned, 2);
    await t.pumpAndSettle();
    expect(at(), 2);
  });

  testWidgets('a short slow drag falls back, a flick turns, both ways', (t) async {
    await show(t);
    for (final dir in [-1.0, 1.0]) {
      final g = await grab(t, dir < 0 ? _right : _left, dir);
      await g.moveBy(Offset(50 * dir, 0));
      await t.pump(const Duration(seconds: 1));
      await g.up();
      await t.pumpAndSettle();
      expect((at(), turned), (1, 1));
    }
    await t.fling(find.byType(PageFlipBook), const Offset(-70, 0), 900);
    await t.pumpAndSettle();
    expect((at(), turned), (2, 2));
    await t.fling(find.byType(PageFlipBook), const Offset(70, 0), 900);
    await t.pumpAndSettle();
    expect((at(), turned), (1, 1));
  });

  testWidgets('a drag turns one leaf at most', (t) async {
    await show(t);
    final g = await grab(t, _right, -1);
    await g.moveBy(const Offset(-900, 0));
    await t.pump();
    expect(at(), 2);
    await g.up();
    await t.pumpAndSettle();
    expect(at(), 2);
  });

  testWidgets('a turning page is caught, and goes the way it was last moved', (t) async {
    await show(t);
    await t.tapAt(_right);
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    // Only touched: it stops, and goes on when let go.
    var g = await t.startGesture(const Offset(200, 350));
    await t.pump(const Duration(seconds: 1));
    final mid = at();
    expect(mid, inExclusiveRange(1.0, 2.0));
    await t.pump(const Duration(seconds: 1));
    expect(at(), mid);
    await g.up();
    await t.pumpAndSettle();
    expect((at(), turned), (2, 2));
    // Caught and pushed back.
    await t.tapAt(_right);
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    g = await grab(t, const Offset(200, 350), 1);
    await g.moveBy(const Offset(10, 0));
    await t.pump(const Duration(seconds: 1));
    await g.up();
    await t.pumpAndSettle();
    expect((at(), turned), (2, 2));
  });

  testWidgets('quick taps each count, and the covers are the ends', (t) async {
    await show(t, z: zine(pages: 20), initial: 0);
    for (var i = 0; i < 3; i++) {
      await t.tapAt(_right);
      await t.pump(const Duration(milliseconds: 60));
    }
    await t.pumpAndSettle();
    expect((at(), turned), (3, 3));
    key.currentState!.jump(10);
    await t.pump();
    await t.tapAt(_right);
    await t.pumpAndSettle();
    expect((at(), turned), (10, 10));
    key.currentState!.jump(0);
    await t.pump();
    await t.tapAt(_left);
    await t.pumpAndSettle();
    expect((at(), turned), (0, 0));
    expect(t.takeException(), isNull);
  });

  testWidgets('keeps six pictures at most', (t) async {
    await show(t, z: zine(pages: 20), initial: 0);
    for (var i = 0; i < 10; i++) {
      key.currentState!.turn(1);
      await t.pumpAndSettle();
      expect(key.currentState!.images.held.length, lessThanOrEqualTo(6));
    }
    expect(key.currentState!.images.held, unorderedEquals([19, 20]));
  });

  testWidgets('a photo that loads late appears on its page', (t) async {
    final photo = (await t.runAsync(() => rootBundle.load('assets/art/soft.3.webp')))!.buffer.asUint8List();
    var there = false;
    await show(t, z: zine(photos: true), cache: PreviewCache((_) async => there ? PreviewData(photo, w: 1000, h: 1414, pw: 100, ph: 141) : null));
    await t.pump();
    final images = key.currentState!.images;
    Future<List<int>> corner() async {
      final img = images[3]!;
      final data = await t.runAsync(() => img.toByteData());
      return data!.buffer.asUint8List((img.width * (img.height ~/ 2) + img.width ~/ 2) * 4, 3).toList();
    }

    expect(images.waiting, contains(3));
    final before = await corner();
    there = true;
    await t.runAsync(() => previews.load([for (var i = 1; i <= 8; i++) 'i$i']));
    await t.pump();
    expect(images.waiting, isEmpty);
    expect(await corner(), isNot(before));
  });

  testWidgets('back sides are not mirrored', (t) async {
    // Page 2 is dark on its left half only.
    final rec = ui.PictureRecorder();
    Canvas(rec)
      ..drawColor(Colors.white, BlendMode.src)
      ..drawRect(const Rect.fromLTWH(0, 0, 50, 141), Paint()..color = Colors.black);
    final png = (await t.runAsync(() async => (await (await rec.endRecording().toImage(100, 141)).toByteData(format: ui.ImageByteFormat.png))!))!;
    final cache = PreviewCache((_) async => PreviewData(png.buffer.asUint8List(), w: 1000, h: 1410, pw: 100, ph: 141));
    await t.runAsync(() => cache.load([for (var i = 1; i <= 8; i++) 'i$i']));
    await show(t, z: zine(photos: true), cache: cache);
    final layer = t.renderObject(find.descendant(of: find.byType(PageFlipBook), matching: find.byType(RepaintBoundary)).first).debugLayer! as OffsetLayer;
    final pixels = (await t.runAsync(() async => (await (await layer.toImage(const Rect.fromLTWH(0, 0, 412, 700))).toByteData())!))!;
    int grey(int x) => pixels.getUint8((350 * 412 + x) * 4);
    // Page 2 spans about x 21 to 206, page 3 from there to 391.
    expect([grey(60) < 80, grey(160) > 150, grey(250) < 80, grey(350) > 150], everyElement(isTrue));
  });

  testWidgets('animations off: no movement, then changes at once on release', (t) async {
    await show(t, still: true);
    final g = await grab(t, _right, -1);
    await g.moveBy(const Offset(-80, 0));
    await t.pump();
    expect(at(), 1);
    await g.up();
    await t.pump();
    expect((at(), turned), (2, 2));
  });
}
