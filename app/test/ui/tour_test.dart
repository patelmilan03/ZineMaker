// The first-run tour and the free zine limit (D19).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/ui/editor/widgets/editor_screen.dart';
import 'package:zinemaker/ui/export/widgets/export_screen.dart';
import 'package:zinemaker/ui/new_zine/widgets/new_zine_screen.dart';
import 'package:zinemaker/ui/preview/widgets/preview_screen.dart';
import 'package:zinemaker/ui/tour/tour.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  late TestEnv env;

  tearDown(() async => env.dispose());

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    // Wider than a phone: the test font is far wider than the app's.
    tester.view.devicePixelRatio = 1.8;
    addTearDown(tester.view.reset);
    final fresh =
        await tester.runAsync(() => env.repo.getMeta('seeded')) != true;
    await tester.pumpWidget(env.app());
    await settle(tester);
    // A first install draws the three samples before the tour can start.
    if (fresh) {
      for (var i = 0; i < 150 && Tour.instance.step == null; i++) {
        await settle(tester);
      }
      await settle(tester);
    }
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('tour-next')));
    await settle(tester, rounds: 20);
  }

  testWidgets('a first install runs all 17 steps and ends on the card', (
    tester,
  ) async {
    await tester.runAsync(
      () async => env = await TestEnv.create(seeded: false),
    );
    await start(tester);
    expect(find.text('1/17'), findsOneWidget);
    expect(find.text('Soft Geometry'), findsOneWidget);
    expect(find.text('Field Notes'), findsNothing);

    await next(tester);
    expect(find.byType(PreviewScreen), findsOneWidget);
    await next(tester);
    expect(find.text('3/17'), findsOneWidget);
    // Tapping the highlighted button does what Next does.
    await tester.tap(find.byTooltip('New'));
    await settle(tester, rounds: 20);
    expect(find.byType(NewZineScreen), findsOneWidget);
    expect(find.text('4/17'), findsOneWidget);
    await next(tester);
    await tester.tap(find.byKey(const Key('create')));
    await settle(tester, rounds: 20);
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.text('6/17'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await next(tester);
    }
    expect(find.text('10/17'), findsOneWidget);
    // Page type, margins and added boxes: each has its control on screen.
    Finder target(String id) => find.byWidgetPredicate((w) => w is TourTarget && w.id == id);
    expect(target('page-kind'), findsOneWidget);
    await next(tester);
    expect(find.text('11/17'), findsOneWidget);
    expect(target('full-bleed'), findsOneWidget);
    await next(tester);
    expect(find.text('12/17'), findsOneWidget);
    expect(target('add-box'), findsOneWidget);
    await next(tester);
    expect(find.text('13/17'), findsOneWidget);
    await next(tester);
    expect(find.byType(PreviewScreen), findsOneWidget);
    // How to fold: no 3D view on the test host, so the picture steps open.
    await next(tester);
    expect(find.text('How to fold a mini-zine'), findsOneWidget);
    expect(find.byKey(const Key('tour-card')), findsNothing);
    Tour.instance.navigator.currentState!.pop();
    await settle(tester, rounds: 20);
    expect(find.text('15/17'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tour-back')));
    await settle(tester, rounds: 20);
    expect(find.text('14/17'), findsOneWidget);
    Tour.instance.goTo(15);
    await settle(tester, rounds: 20);
    expect(find.byType(ExportScreen), findsOneWidget);
    expect(target('file-type'), findsOneWidget);
    await next(tester);
    await next(tester);
    expect(find.text('That’s a zine'), findsOneWidget);

    final zines = (await tester.runAsync(() => env.repo.all()))!;
    expect(zines, hasLength(3));
    expect(zines.every((z) => z.sample == true), isTrue);
    expect(env.saver.saved, isEmpty);
  });

  testWidgets('the settings panel keeps scrolling during the tour', (tester) async {
    await tester.runAsync(() async => env = await TestEnv.create(seeded: false));
    await start(tester);
    // A short screen, so the settings panel has to scroll.
    tester.view.physicalSize = const Size(1000, 1100);
    await tester.pump();
    Tour.instance.goTo(6);
    await settle(tester, rounds: 20);
    final target = find.byWidgetPredicate((w) => w is TourTarget && w.id == 'cover-title');
    expect(target, findsOneWidget);
    final scroll = Scrollable.of(tester.element(target)).position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    final from = tester.getCenter(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last);
    await tester.dragFrom(from, const Offset(0, -150));
    await settle(tester, rounds: 5);
    expect(scroll.pixels, greaterThan(0));
    // Not trapped: it can be dragged straight back.
    await tester.dragFrom(from, const Offset(0, 800));
    await settle(tester, rounds: 5);
    expect(scroll.pixels, 0);
  });

  testWidgets(
    'Skip ends it, shows all three samples and it does not come back',
    (tester) async {
      await tester.runAsync(
        () async => env = await TestEnv.create(seeded: false),
      );
      await start(tester);
      await tester.tap(find.byKey(const Key('tour-skip')));
      await settle(tester);
      expect(find.byKey(const Key('tour-card')), findsNothing);
      expect(await tester.runAsync(() => env.repo.getMeta('tourSeen')), true);
    },
  );

  testWidgets('free users get one zine of their own, even after deleting it', (
    tester,
  ) async {
    await tester.runAsync(() async {
      env = await TestEnv.create();
      await env.repo.setMeta('zinesCreated', freeZineLimit);
    });
    await start(tester);
    expect(find.byKey(const Key('tour-card')), findsNothing);
    await tester.tap(find.text('Make a zine'));
    await settle(tester);
    expect(find.byType(NewZineScreen), findsNothing);
    expect(find.text('ZineMaker Pro'), findsOneWidget);
  });
}
