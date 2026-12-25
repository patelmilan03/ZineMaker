// Hands-free folding: "next" and "back" heard once each, the volume buttons,
// and what happens when the phone can't or may not listen.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/hands_free.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/ui/fold/widgets/fold_screen.dart';

import 'support/test_app.dart';

Future<void> _settle(WidgetTester t, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 80));
  }
}

void main() {
  group('spoken commands', () {
    test('a word that keeps arriving counts once', () {
      final c = SpokenCommands();
      expect(c.hear(const Heard('ne')), isEmpty);
      expect(c.hear(const Heard('next')), [1]);
      expect(c.hear(const Heard('Next')), isEmpty);
      expect(c.hear(const Heard('next next')), [1]);
      expect(c.hear(const Heard('next next back')), [-1]);
      expect(c.hear(const Heard('Next, next, back.', done: true)), isEmpty);
      expect(c.hear(const Heard('next')), [1]); // a new sentence
    });

    test('a guess that changes its mind does not step again', () {
      final c = SpokenCommands();
      expect(c.hear(const Heard('next')), [1]);
      expect(c.hear(const Heard('text')), isEmpty);
      expect(c.hear(const Heard('next')), isEmpty);
      expect(c.hear(const Heard('', done: true)), isEmpty);
      expect(c.hear(const Heard('next', done: true)), [1]);
    });

    test('only whole words', () {
      expect(SpokenCommands().hear(const Heard('nextdoor background backwards', done: true)), isEmpty);
    });
  });

  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  /// The booklet guide; its first screen, or past it with [start].
  Future<void> open(WidgetTester t, {bool start = true}) async {
    await t.runAsync(() => env.repo.put(createZine(const CreateZineOptions(format: ZineFormat.booklet, pageCount: 8, paper: Paper.a4, name: 'Folds'))));
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 1.8;
    addTearDown(t.view.reset);
    await t.pumpWidget(env.app());
    await _settle(t);
    await t.tap(find.byTooltip('How to fold'));
    await _settle(t);
    if (!start) return;
    await t.tap(find.byKey(const Key('start-folding')));
    await _settle(t);
  }

  Future<void> send(WidgetTester t, HandsEvent e) async {
    env.hands.heard.add(e);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Finder at(int step) => find.text('Step $step of 4');

  testWidgets('nothing listens before "Start folding", nor after the guide', (t) async {
    await open(t, start: false);
    expect(find.text('Your hands will be busy'), findsOneWidget);
    expect((env.hands.asked, env.hands.volume, env.hands.awake), (0, false, false));
    await t.tap(find.byKey(const Key('start-folding')));
    await _settle(t);
    expect((env.hands.listening, env.hands.volume, env.hands.awake), (true, true, true));
    expect(find.text('Say “next” or “back”'), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await _settle(t);
    expect(find.byType(FoldScreen), findsNothing);
    expect((env.hands.listening, env.hands.volume, env.hands.awake), (false, false, false));
  });

  testWidgets('voice and volume change the step; "next" after the last one ends it', (t) async {
    await open(t);
    expect(at(1), findsOneWidget);
    await send(t, const Heard('next'));
    expect(at(2), findsOneWidget);
    expect(find.text('Heard “next”'), findsOneWidget);
    await t.pump(const Duration(milliseconds: 1400));
    expect(find.text('Say “next” or “back”'), findsOneWidget);
    await send(t, const Heard('next back', done: true));
    expect(at(1), findsOneWidget);
    await send(t, const VolumePressed(up: false));
    expect(at(1), findsOneWidget); // nothing before the first
    for (final step in [2, 3, 4]) {
      await send(t, const VolumePressed(up: true));
      expect(at(step), findsOneWidget);
    }
    await send(t, const VolumePressed(up: true));
    await _settle(t);
    expect(find.byType(FoldScreen), findsNothing);
  });

  testWidgets('a no to the microphone is remembered; the other ways still work', (t) async {
    env.hands.answer = VoiceStart.denied;
    await open(t);
    await send(t, const VolumePressed(up: true));
    expect(at(2), findsOneWidget);
    expect(await t.runAsync(() => env.repo.getMeta('handsFree')), {'voice': false, 'volume': true});
    // Changed their mind.
    env.hands.answer = VoiceStart.listening;
    await t.tap(find.text('Allow the microphone'));
    await _settle(t);
    expect(find.text('Say “next” or “back”'), findsOneWidget);
    expect(await t.runAsync(() => env.repo.getMeta('handsFree')), {'voice': true, 'volume': true});
  });

  testWidgets('blocked in Android: its settings open, and coming back listens', (t) async {
    env.hands.answer = VoiceStart.blocked;
    await open(t);
    await t.tap(find.text('Allow the microphone in Settings'));
    expect(env.hands.settingsOpened, 1);
    env.hands.answer = VoiceStart.listening;
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await _settle(t);
    expect(find.text('Say “next” or “back”'), findsOneWidget);
  });

  testWidgets('does not listen while the app is out of sight', (t) async {
    await open(t);
    // Android's own question only makes the app inactive.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(env.hands.listening, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(env.hands.listening, isFalse);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      t.binding.handleAppLifecycleStateChanged(s);
    }
    await _settle(t);
    expect((env.hands.listening, env.hands.asked), (true, 2));
    await send(t, const VoiceStopped());
    await t.tap(find.text('Not listening. Tap to try again'));
    await _settle(t);
    expect(env.hands.asked, 3);
  });

  testWidgets('a phone that cannot listen says so and never asks', (t) async {
    env.hands.canListen = false;
    await open(t, start: false);
    expect(find.text('This phone can’t recognise speech by itself.'), findsOneWidget);
    await t.tap(find.byKey(const Key('start-folding')));
    await _settle(t);
    expect(env.hands.asked, 0);
    expect(find.text('Volume up for next'), findsOneWidget);
  });

  testWidgets('switches are kept; with both off nothing is taken over', (t) async {
    await open(t, start: false);
    await t.tap(find.byKey(const Key('hands-voice')));
    await t.tap(find.byKey(const Key('hands-volume')));
    await _settle(t);
    expect(await t.runAsync(() => env.repo.getMeta('handsFree')), {'voice': false, 'volume': false});
    await t.tap(find.byKey(const Key('start-folding')));
    await _settle(t);
    expect((env.hands.asked, env.hands.volume, env.hands.awake), (0, false, true));
    expect(find.byKey(const Key('hands-chip')), findsNothing);
    await send(t, const Heard('next', done: true));
    expect(at(1), findsOneWidget);
  });
}
