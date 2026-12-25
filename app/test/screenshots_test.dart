// Main screens as PNGs, to compare with the web's (web/scripts/screenshots.mjs).
// Skipped in normal runs:  SCREENSHOTS=1 flutter test test/screenshots_test.dart
// Writes build/screenshots/<theme>-<screen>.png.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinemaker/data/services/hands_free.dart';
import 'package:zinemaker/data/services/starters.dart';
import 'package:zinemaker/ui/core/app_providers.dart';
import 'package:zinemaker/ui/core/theme.dart';
import 'package:zinemaker/ui/core/theme_controller.dart';
import 'package:zinemaker/ui/welcome/widgets/welcome_screen.dart';

import 'ui/support/test_app.dart';

Future<void> _loadFonts() async {
  const families = {
    'AnekLatin': ['AnekLatin-Regular', 'AnekLatin-Medium', 'AnekLatin-SemiBold', 'AnekLatin-Bold', 'AnekLatin-ExtraBold'],
    'AnekLatinNarrow': ['AnekLatinNarrow-ExtraBold'],
    'AnekLatinWide': ['AnekLatinWide-ExtraBold'],
    'Courier Prime': ['CourierPrime-Regular', 'CourierPrime-Bold'],
    'Lora': ['Lora-Regular', 'Lora-Bold'],
    'Caveat': ['Caveat-Regular', 'Caveat-Bold'],
    'Inter': ['Inter-Regular', 'Inter-Bold'],
    'Oswald': ['Oswald-Regular', 'Oswald-Bold'],
    'Playfair Display': ['PlayfairDisplay-Bold', 'PlayfairDisplay-Black'],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
    }
    await loader.load();
  }
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  final wanted = Platform.environment['SCREENSHOTS'] == '1';

  for (final (theme, mode) in const [('mat', 'day'), ('mat', 'night'), ('lime', 'day'), ('dark', 'day')]) {
    final label = mode == 'night' ? '$theme-night' : theme;
    testWidgets('screenshots, $label', (tester) async {
      await tester.runAsync(_loadFonts);
      // Tests draw shadows as solid blocks; these pictures want the real ones.
      debugDisableShadows = false;
      final env = (await tester.runAsync(() => TestEnv.create()))!;
      await tester.runAsync(() async {
        await env.repo.setMeta(themeMetaKey, theme);
        await env.repo.setMeta(modeMetaKey, mode);
        await loadSavedTheme(env.repo);
        // The three starters as made zines, so every screen has real pages.
        for (final (i, s) in starters.indexed) {
          final zine = createZine(
            CreateZineOptions(
              format: i == 1 ? ZineFormat.booklet : ZineFormat.mini,
              pageCount: 8,
              paper: Paper.a4,
              name: s.title,
            ),
            ModelDeps(now: () => 1000 + i),
          );
          await env.repo.put(await keepArt(startWith(zine, s), images: env.services.images, importer: env.services.importer));
        }
      });
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: boundary, child: env.app()));
      await _settle(tester);

      Future<void> shot(String name) async {
        await tester.runAsync(() async {
          final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/screenshots/$label-$name.png');
          await file.create(recursive: true);
          await file.writeAsBytes(data!.buffer.asUint8List());
        });
      }

      Future<void> open(Finder button) async {
        await tester.tap(button.first);
        await _settle(tester);
      }

      Future<void> back() async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await _settle(tester);
      }

      await shot('home');
      await open(find.byTooltip('Show as a grid'));
      await shot('grid');
      await open(find.byTooltip('Show big covers'));
      await open(find.byTooltip('Menu'));
      await shot('menu');
      await open(find.text('Look'));
      await shot('look');
      await back();
      await open(find.byKey(const Key('new-zine')));
      await shot('new');
      await open(find.byKey(const Key('starter-photo')));
      await shot('starter');
      await open(find.byKey(const Key('use-starter')));
      await shot('details');
      await back();
      await back();
      await back();
      await open(find.byType(PageView));
      await tester.tapAt(const Offset(300, 350));
      await _settle(tester);
      await shot('preview');
      final book = tester.getRect(find.byKey(const Key('book')));
      final page = await tester.startGesture(book.centerRight - const Offset(20, 0));
      await page.moveBy(const Offset(-20, 0));
      for (final (i, dx) in const [100.0, 80.0, 60.0].indexed) {
        await page.moveBy(Offset(-dx, 0));
        await tester.pump();
        await shot('preview-turn${i + 1}');
      }
      await page.up();
      await _settle(tester);
      await back();
      await open(find.byKey(const Key('edit-centre')));
      await open(find.byKey(const Key('next-spread')));
      await shot('editor');
      await open(find.byKey(const Key('tab-text')));
      await shot('editor-text');
      await open(find.byKey(const Key('tab-page')));
      await open(find.byKey(const Key('tool-background')));
      await shot('editor-tray');
      await open(find.byKey(const Key('tray-done')));
      await open(find.byKey(const Key('tab-zine')));
      await open(find.byKey(const Key('tool-pages')));
      await shot('pages');
      await back();
      await open(find.byTooltip('Print or share'));
      await shot('check');
      await open(find.byKey(const Key('check-next')));
      await shot('export');
      await open(find.byKey(const Key('way-pictures')));
      await open(find.byKey(const Key('export-pictures')));
      await shot('pictures');
      await back();
      await open(find.byKey(const Key('way-video')));
      await shot('export-video');
      await open(find.byKey(const Key('export-video')));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await shot('video');
      await open(find.text('Wide'));
      await shot('video-wide');
      await back();
      await open(find.byKey(const Key('way-print')));
      await tester.scrollUntilVisible(find.text('How to fold'), 200, scrollable: find.byType(Scrollable).last);
      await open(find.text('How to fold'));
      await shot('fold-setup');
      await open(find.byKey(const Key('start-folding')));
      env.hands.heard.add(const Heard('next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await shot('fold-steps');

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(env.dispose);
      debugDisableShadows = true;
    }, skip: !wanted);
  }

  testWidgets('screenshots, first launch', (tester) async {
    await tester.runAsync(_loadFonts);
    debugDisableShadows = false;
    final env = (await tester.runAsync(() => TestEnv.create()))!;
    await tester.runAsync(() => loadSavedTheme(env.repo));
    await tester.runAsync(() => env.services.previews.load(borrowedPhotos));
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: boundary,
      child: ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(env.services)],
        child: MaterialApp(debugShowCheckedModeBanner: false, theme: zmTheme(), home: WelcomeScreen(onDone: (_) {})),
      ),
    ));
    // The app shows the welcome once the library is open.
    final container = ProviderScope.containerOf(tester.element(find.byType(WelcomeScreen)));
    await tester.runAsync(() => container.read(libraryProvider.future));
    await _settle(tester);
    var n = 0;
    Future<void> shot() => tester.runAsync(() async {
          final box = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final data = await (await box.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/screenshots/welcome-${++n}.png');
          await file.create(recursive: true);
          await file.writeAsBytes(data!.buffer.asUint8List());
        });
    await shot();
    for (final next in [find.byKey(const Key('welcome-start')), find.text('A trip or a walk'), find.byKey(const Key('welcome-next')), find.byKey(const Key('welcome-borrow'))]) {
      await tester.tap(next);
      await _settle(tester);
      await shot();
    }
    for (var i = 0; i < 10 && find.byKey(const Key('welcome-flip')).evaluate().isEmpty; i++) {
      await _settle(tester);
    }
    await shot();
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(env.dispose);
    debugDisableShadows = true;
  }, skip: !wanted);
}
