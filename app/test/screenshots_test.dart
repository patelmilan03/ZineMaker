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
import 'package:zinemaker/ui/core/theme_controller.dart';

import 'ui/support/test_app.dart';

Future<void> _loadFonts() async {
  const families = {
    'Rubik': ['Rubik-SemiBold', 'Rubik-Bold', 'Rubik-ExtraBold'],
    'PlusJakartaSans': [
      'PlusJakartaSans-Regular',
      'PlusJakartaSans-Medium',
      'PlusJakartaSans-SemiBold',
      'PlusJakartaSans-Bold',
      'PlusJakartaSans-ExtraBold',
    ],
    'Courier Prime': ['CourierPrime-Regular', 'CourierPrime-Bold'],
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

  for (final theme in ['lime', 'dark']) {
    testWidgets('screenshots, $theme', (tester) async {
      await tester.runAsync(_loadFonts);
      final env = (await tester.runAsync(TestEnv.create))!;
      await tester.runAsync(
        () => env.repo.put(
          createZine(
            CreateZineOptions(
              format: ZineFormat.mini,
              pageCount: 8,
              paper: Paper.a4,
              name: 'Field Notes',
            ),
            ModelDeps(now: () => 1000),
          ),
        ),
      );
      await tester.runAsync(() async {
        await env.repo.setMeta(themeMetaKey, theme);
        await loadSavedTheme(env.repo);
      });
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(key: boundary, child: env.app()));
      await _settle(tester);

      Future<void> shot(String name) async {
        await tester.runAsync(() async {
          final box =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          final image = await box.toImage(pixelRatio: 2);
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File('build/screenshots/$theme-$name.png');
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
      await open(find.byTooltip('Menu'));
      await shot('menu');
      await back();
      await open(find.byTooltip('New'));
      await shot('new');
      await back();
      await open(find.byTooltip('Edit'));
      await shot('editor');
      await open(
        find.byTooltip('Export').evaluate().isEmpty
            ? find.text('Export')
            : find.byTooltip('Export'),
      );
      await shot('export');

      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(env.dispose);
    }, skip: !wanted);
  }
}
