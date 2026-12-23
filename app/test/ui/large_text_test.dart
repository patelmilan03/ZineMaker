// A small phone with text at 150%: nothing may overflow. Uses the app's real
// font, because the test font is far wider.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/starters.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';

import 'support/test_app.dart';

void main() {
  testWidgets('every main screen fits a small phone with large text', (tester) async {
    await tester.runAsync(() async {
      for (final (family, files) in const [
        ('AnekLatin', ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']),
        ('AnekLatinNarrow', ['ExtraBold']),
        ('AnekLatinWide', ['ExtraBold']),
      ]) {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(rootBundle.load('assets/fonts/$family-$f.ttf'));
        }
        await loader.load();
      }
    });
    final env = (await tester.runAsync(() => TestEnv.create()))!;
    final zine = createZine(const CreateZineOptions(format: ZineFormat.booklet, pageCount: 20, paper: Paper.a4, name: 'A rather long name for a zine about walks'));
    await tester.runAsync(() => env.repo.put(startWith(zine, starters.first)));
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2; // 360 × 640
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(env.app());

    Future<void> settle() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 80));
      }
    }

    Future<void> go(String where, Finder f) async {
      await tester.ensureVisible(f.first);
      await tester.pump();
      await tester.tap(f.first);
      await settle();
      expect(tester.takeException(), isNull, reason: where);
    }

    Finder key(String k) => find.byKey(Key(k));
    Future<void> back(String where) async {
      await tester.binding.handlePopRoute();
      await settle();
      expect(tester.takeException(), isNull, reason: 'back from $where');
    }

    await settle();
    expect(tester.takeException(), isNull, reason: 'home');
    await go('menu', find.byTooltip('Menu'));
    await go('look', find.text('Look'));
    await back('look');
    await go('grid', find.byTooltip('Show as a grid'));
    await go('covers', find.byTooltip('Show big covers'));
    await go('new', key('new-zine'));
    await go('starter', key('starter-photo'));
    await go('details', key('use-starter'));
    await go('booklet', find.text('Booklet'));
    await back('details');
    await back('starter');
    await back('new');
    await go('editor', key('edit-centre'));
    for (final tab in ['text', 'page', 'zine', 'photo']) {
      await go('$tab tab', key('tab-$tab'));
    }
    await go('crop', key('tool-crop'));
    await go('done', key('tray-done'));
    await go('text', key('tab-text'));
    await go('write', key('write'));
    await go('done', key('tray-done'));
    await go('page', key('tab-page'));
    await go('background', key('tool-background'));
    await go('done', key('tray-done'));
    await go('zine', key('tab-zine'));
    await go('pages', key('tool-pages'));
    await back('pages');
    await go('check', find.byTooltip('Print or share'));
    await go('export', key('check-next'));
    await go('file', key('way-file'));
    await go('pictures card', key('way-pictures'));
    await go('pictures', key('export-pictures'));
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(env.dispose);
  });
}
