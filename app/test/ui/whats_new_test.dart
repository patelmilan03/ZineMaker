// What's new: once after an update, never on a first install, always in the menu.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/whats_new.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/ui/welcome/widgets/welcome_screen.dart';

import 'support/test_app.dart';

Future<void> settle(WidgetTester tester, {int rounds = 20}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final sheet = find.byKey(const Key('whats-new'));
  final tip = find.byKey(const Key('tip'));

  test('tells only what came after the last one seen, or the latest', () {
    Release r(String id) => (id: id, date: id, items: const []);
    final all = [r('c'), r('b'), r('a')];
    List<String> ids(Object? seen) => [for (final x in unseenReleases(seen, all)) x.id];
    expect(ids('a'), ['c', 'b']);
    expect(ids('c'), isEmpty);
    expect(ids(null), ['c']);
    expect(ids('gone'), ['c']);
  });

  Future<TestEnv> start(WidgetTester tester, {required bool seeded}) async {
    final env = (await tester.runAsync(() => TestEnv.create(seeded: seeded, tips: true, news: true)))!;
    addTearDown(env.dispose);
    if (seeded) {
      await tester.runAsync(() => env.repo.put(createZine(
          const CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: defaultPaper, name: 'Mine'))));
    }
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 1.8;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await settle(tester);
    return env;
  }

  Future<void> restart(WidgetTester tester, TestEnv env) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(env.app());
    await settle(tester);
  }

  testWidgets('shows once after an update, then the first tip', (tester) async {
    final env = await start(tester, seeded: true);
    expect(sheet, findsOneWidget);
    expect(tip, findsNothing);
    await tester.ensureVisible(find.byKey(const Key('whats-new-ok')));
    await tester.tap(find.byKey(const Key('whats-new-ok')));
    await settle(tester);
    expect(sheet, findsNothing);
    expect(tip, findsOneWidget);
    await tester.tap(find.byKey(const Key('tip-ok')));
    await restart(tester, env);
    expect(sheet, findsNothing);
    await tester.tap(find.byTooltip('Menu'));
    await settle(tester);
    await tester.ensureVisible(find.text('What’s new'));
    await tester.tap(find.text('What’s new'));
    await settle(tester);
    expect(sheet, findsOneWidget);
  });

  testWidgets('a first install is up to date, also after a restart', (tester) async {
    final env = await start(tester, seeded: false);
    for (var i = 0; i < 100 && find.byType(WelcomeScreen).evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(sheet, findsNothing);
    await restart(tester, env);
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(sheet, findsNothing);
  });
}
