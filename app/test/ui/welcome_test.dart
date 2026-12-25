// First launch: Staple's chat makes a real zine, and tips show once.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/ui/core/palette.dart';
import 'package:zinemaker/ui/core/theme.dart';
import 'package:zinemaker/ui/preview/widgets/preview_screen.dart';
import 'package:zinemaker/ui/welcome/widgets/welcome_screen.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Future<void> waitFor(WidgetTester tester, Finder f) async {
  for (var i = 0; i < 150 && f.evaluate().isEmpty; i++) {
    await settle(tester);
  }
  expect(f, findsOneWidget);
}

void main() {
  late TestEnv env;

  tearDown(() async {
    Zm.use(zmPaletteById('mat'));
    await env.dispose();
  });

  Future<void> start(WidgetTester tester, {bool tips = false}) async {
    // A first install draws the three samples before the welcome shows.
    env = (await tester.runAsync(() => TestEnv.create(seeded: false, tips: tips)))!;
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1.8;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await waitFor(tester, find.byType(WelcomeScreen));
  }

  testWidgets('three answers make a zine to flip through', (tester) async {
    await start(tester);
    await tester.tap(find.byKey(const Key('welcome-start')));
    await settle(tester);
    await tester.tap(find.text('A trip or a walk'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('theme-tangerine')));
    await settle(tester);
    expect(Zm.palette.id, 'tangerine');
    await tester.tap(find.byKey(const Key('welcome-next')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('welcome-borrow')));
    await waitFor(tester, find.byKey(const Key('welcome-flip')));
    await tester.tap(find.byKey(const Key('welcome-flip')));
    await settle(tester);
    expect(find.byType(PreviewScreen), findsOneWidget);
    final zines = await tester.runAsync(() => env.repo.all());
    final mine = zines!.where((z) => z.sample != true).single;
    expect(mine.pages.where((p) => p.photo != null), hasLength(7));
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(mine.name), findsOneWidget); // in front on the mat
  });

  testWidgets('skip shows the samples, with the first tip once', (tester) async {
    await start(tester, tips: true);
    await tester.tap(find.text('Skip'));
    await settle(tester, rounds: 24);
    expect(find.text('Soft Geometry'), findsOneWidget);
    expect(find.text('Sample'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tip-ok')));
    await settle(tester);
    expect(find.byKey(const Key('tip')), findsNothing);
    // A restart shows neither again.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(env.app());
    await settle(tester, rounds: 30);
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.byKey(const Key('tip')), findsNothing);
  });
}
