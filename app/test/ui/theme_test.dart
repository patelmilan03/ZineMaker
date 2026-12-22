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
    Zm.use(zmPaletteById('lime'));
  });
  tearDown(() async {
    Zm.use(zmPaletteById('lime'));
    await env.dispose();
  });

  test('eight themes, ids unique, lime is the fallback', () {
    expect(zmPalettes.length, 8);
    expect({for (final p in zmPalettes) p.id}.length, 8);
    expect(zmPaletteById('nope').id, 'lime');
    expect(zmPaletteById(null).id, 'lime');
  });

  test('every theme keeps text readable on paper and on its action colour', () {
    double ratio(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    for (final p in zmPalettes) {
      expect(ratio(p.text, p.paper), greaterThanOrEqualTo(4.5), reason: '${p.id} text on paper');
      expect(ratio(p.onAction, p.action), greaterThanOrEqualTo(4.5), reason: '${p.id} label on primary');
      expect(ratio(p.onAction2, p.action2), greaterThanOrEqualTo(4.5), reason: '${p.id} label on secondary');
    }
  });

  test('the saved theme is read back and unknown ids fall back to lime', () async {
    await env.repo.setMeta(themeMetaKey, 'midnight');
    await loadSavedTheme(env.repo);
    expect(Zm.palette.id, 'midnight');
    await env.repo.setMeta(themeMetaKey, 'gone');
    await loadSavedTheme(env.repo);
    expect(Zm.palette.id, 'lime');
  });

  testWidgets('picking a theme in the menu recolours the app and is saved', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await settle(tester);

    await tester.tap(find.byTooltip('Menu'));
    await settle(tester);
    expect(find.text('THEME'), findsOneWidget);
    expect(find.text('In use'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('theme-bubblegum')));
    await tester.tap(find.byKey(const ValueKey('theme-bubblegum')));
    await settle(tester);

    expect(Zm.palette.id, 'bubblegum');
    expect(Zm.action, const Color(0xFFFF4FA3));
    final saved = await tester.runAsync(() => env.repo.getMeta(themeMetaKey));
    expect(saved, 'bubblegum');
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!.scaffoldBackgroundColor, Zm.paper);
  });
}
