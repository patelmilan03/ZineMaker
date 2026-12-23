import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/ui/core/palette.dart';
import 'package:zinemaker/ui/core/theme.dart';
import 'package:zinemaker/ui/core/theme_controller.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late TestEnv env;

  setUp(() async {
    env = await TestEnv.create();
    zmMode = ZmMode.auto;
    Zm.use(zmPaletteById('mat'), night: false);
  });
  tearDown(() async {
    zmMode = ZmMode.auto;
    Zm.use(zmPaletteById('mat'), night: false);
    await env.dispose();
  });

  test('nine looks, ids unique, the cutting mat is the fallback', () {
    expect(zmPalettes.length, 9);
    expect({for (final p in zmPalettes) p.id}.length, 9);
    expect(zmPaletteById('nope').id, 'mat');
    expect(zmPaletteById(null).id, 'mat');
  });

  test('every theme keeps text readable on paper and on its action colour', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final p in zmPalettes) {
      for (final m in [p.day, p.night]) {
        expect(ratio(m.text, m.surface), greaterThanOrEqualTo(4.5), reason: '${p.id} text on panels');
        expect(ratio(m.onAction, m.action), greaterThanOrEqualTo(4.5), reason: '${p.id} label on primary');
        // The outline of a chosen filter, which is filled with the main colour.
        expect(ratio(m.onMat, m.mat), greaterThanOrEqualTo(3), reason: '${p.id} filter on the mat');
        expect(ratio(m.onMat, m.mat), greaterThanOrEqualTo(4.5), reason: '${p.id} text on the mat');
        expect(ratio(m.onEd, m.edMat), greaterThanOrEqualTo(4.5), reason: '${p.id} text on the editor mat');
      }
      expect(ratio(p.onAction2, p.action2), greaterThanOrEqualTo(4.5), reason: '${p.id} label on secondary');
    }
  });

  test('the saved theme is read back and unknown ids fall back to the mat', () async {
    await env.repo.setMeta(themeMetaKey, 'midnight');
    await loadSavedTheme(env.repo);
    expect(Zm.palette.id, 'midnight');
    await env.repo.setMeta(themeMetaKey, 'gone');
    await loadSavedTheme(env.repo);
    expect(Zm.palette.id, 'mat');
  });

  testWidgets('picking a theme in the menu recolours the app and is saved', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await settle(tester);

    await tester.tap(find.byTooltip('Menu'));
    await settle(tester);
    await tester.tap(find.text('Look'));
    await settle(tester);
    expect(find.text('In use'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('theme-bubblegum')));
    await tester.tap(find.byKey(const ValueKey('theme-bubblegum')));
    await settle(tester);

    expect(Zm.palette.id, 'bubblegum');
    expect(Zm.action, const Color(0xFFC8F031));
    expect(await tester.runAsync(() => env.repo.getMeta(themeMetaKey)), 'bubblegum');
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!.scaffoldBackgroundColor, Zm.mat);

    // Night keeps the look and darkens the mat.
    final day = Zm.mat;
    await tester.tap(find.text('Night'));
    await settle(tester);
    expect(Zm.night, isTrue);
    expect(Zm.mat, isNot(day));
    expect(Zm.surface.computeLuminance(), lessThan(0.1)); // panels go dark too
    expect(await tester.runAsync(() => env.repo.getMeta(modeMetaKey)), 'night');
  });

  testWidgets('follows the phone between day and night', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(env.app());
    await settle(tester);
    expect(Zm.night, isFalse);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await settle(tester);
    expect(Zm.night, isTrue);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await settle(tester);
    expect(Zm.night, isFalse);
  });
}
