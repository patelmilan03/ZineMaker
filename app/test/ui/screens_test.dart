import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/posthog_setup.dart';
import 'package:zinemaker/data/services/starters.dart' show artBytes;
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/decor.dart';
import 'package:zinemaker/domain/core/items.dart';
import 'package:zinemaker/domain/core/layout.dart' show PhotoMode;
import 'package:zinemaker/domain/core/looks.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/ui/core/tips.dart';
import 'package:zinemaker/ui/core/zm_widgets.dart' show promptDialog;
import 'package:zinemaker/ui/editor/widgets/editor_screen.dart';
import 'package:zinemaker/ui/editor/widgets/photo_picker.dart';
import 'package:zinemaker/ui/export/widgets/export_screen.dart';
import 'package:zinemaker/ui/fold/widgets/folded_screen.dart';
import 'package:zinemaker/ui/home/widgets/home_screen.dart';
import 'package:zinemaker/ui/new_zine/widgets/details_screen.dart' show sizeNote;
import 'package:zinemaker/ui/preview/widgets/preview_screen.dart';

import 'support/test_app.dart';

Zine _zine(String name, {ZineFormat format = ZineFormat.mini, int at = 1000}) => createZine(
      CreateZineOptions(format: format, pageCount: 8, paper: Paper.a4, name: name),
      ModelDeps(now: () => at),
    );

/// Pumps while real async work (database, files, images) completes.
Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Waits for slow work, such as the test's own JPEG encoder.
Future<void> until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 60 && !done(); i++) {
    await settle(tester, rounds: 8);
  }
  expect(done(), isTrue);
}

bool shown(Finder f) => f.evaluate().isNotEmpty;

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() async {
    resetPhotoPicker();
    await env.dispose();
  });

  Future<void> start(WidgetTester tester, [List<Zine> zines = const []]) async {
    await tester.runAsync(() async {
      for (final z in zines) {
        await env.repo.put(z);
      }
    });
    tester.view.physicalSize = const Size(1080, 2340);
    // Wider than a phone: the test font is far wider than the app's.
    tester.view.devicePixelRatio = 1.8;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder f, {int rounds = 12}) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await settle(tester, rounds: rounds);
  }

  Future<void> tapKey(WidgetTester tester, String key, {int rounds = 12}) => tap(tester, find.byKey(Key(key)), rounds: rounds);

  Future<List<Zine>> all(WidgetTester tester) async => (await tester.runAsync(() => env.repo.all()))!;

  /// The one stored zine, after autosave.
  Future<Zine> stored(WidgetTester tester) async {
    await settle(tester, rounds: 20);
    return (await all(tester)).single;
  }

  Finder page(int n) => find.byKey(ValueKey('page-$n'));

  test('size note under the paper choice', () {
    expect(sizeNote(ZineFormat.booklet, 8, Paper.a4), '2 sheets. Finished page 14.9 by 21 cm.');
    expect(sizeNote(ZineFormat.mini, 8, Paper.letter), '1 sheet. Finished page 2.8 by 4.3 in.');
  });

  group('home', () {
    testWidgets('an empty mat offers photos and other ways to start', (tester) async {
      await start(tester);
      expect(find.text('Nothing on the mat. Suspiciously tidy.'), findsOneWidget);
      expect(find.text('Make one from my photos'), findsOneWidget);
      await tap(tester, find.text('Other ways to start'));
      expect(find.text('What is it for?'), findsOneWidget);
    });

    testWidgets('the most recently edited zine is in front, with its actions', (tester) async {
      await start(tester, [_zine('First', at: 1000), _zine('Second', at: 2000)]);
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('Mini-zine, 8 pages'), findsOneWidget);
      expect(find.text('Draft'), findsOneWidget);
      for (final a in ['Edit', 'Print or share', 'How to fold', 'More']) {
        expect(find.byTooltip(a), findsOneWidget);
      }
    });

    testWidgets('the last cover is a blank sheet that starts a new zine', (tester) async {
      await start(tester, [_zine('Only')]);
      await tester.fling(find.byKey(const Key('carousel')), const Offset(-300, 0), 1200);
      await settle(tester, rounds: 20);
      expect(find.text('From your photos, a starter or empty pages'), findsOneWidget);
      await tester.tap(find.byKey(const Key('carousel')));
      await settle(tester);
      expect(find.text('What is it for?'), findsOneWidget);
    });

    testWidgets('marked as printed, a zine moves to that filter of the grid', (tester) async {
      await start(tester, [_zine('One', at: 1000), _zine('Two', at: 2000)]);
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Mark as printed'));
      expect(find.text('Printed'), findsOneWidget);
      await tap(tester, find.byTooltip('Show as a grid'));
      expect(find.text('One'), findsOneWidget);
      expect(find.text('Two'), findsOneWidget);
      await tap(tester, find.text('Drafts'));
      expect(find.text('Two'), findsNothing);
      // The choice of grid and the printed mark survive a restart.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(env.app());
      await settle(tester);
      expect(find.text('Your zines'), findsOneWidget);
      expect(find.text('Printed'), findsNWidgets(2)); // the filter and the tag
    });

    testWidgets('search finds by name and opens the zine', (tester) async {
      await start(tester, [_zine('Garden'), _zine('Street')]);
      await tap(tester, find.byTooltip('Search your zines'));
      await tester.enterText(find.byKey(const Key('search')), 'xyz');
      await tester.pump();
      expect(find.text('No zine is called “xyz”.'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('search')), 'gard');
      await tester.pump();
      expect(find.text('Street'), findsNothing);
      await tap(tester, find.text('Garden'));
      expect(find.byType(PreviewScreen), findsOneWidget);
    });

    testWidgets('a phone on its side fits covers and words (#68)', (tester) async {
      await tester.runAsync(() => env.repo.put(_zine('Wide')));
      tester.view.physicalSize = const Size(2340, 1080);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(env.app());
      await settle(tester);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(find.byKey(const Key('carousel'))).height, greaterThan(150));
    });

    testWidgets('delete asks first', (tester) async {
      await start(tester, [_zine('Gone')]);
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Delete'));
      await tap(tester, find.text('Keep it'));
      expect(await all(tester), hasLength(1));
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Delete'));
      await tap(tester, find.text('Delete'));
      expect(await all(tester), isEmpty);
    });
  });

  testWidgets('usage statistics are on until switched off under Privacy', (tester) async {
    const channel = MethodChannel('posthog_flutter');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
    postHogTokenForTest = 'phc_test';
    addTearDown(() {
      postHogTokenForTest = null;
      usageStatsAllowed.value = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    });
    await tester.runAsync(() => loadUsageStatsChoice(env.repo));
    await start(tester, [_zine('Here')]);
    await tap(tester, find.byTooltip('Menu'));
    await tap(tester, find.text('Privacy'));
    bool on() => tester.widget<SwitchListTile>(find.byKey(const Key('usage-stats'))).value;
    expect(on(), isTrue);
    await tap(tester, find.text('Allow usage statistics'));
    await settle(tester);
    expect(on(), isFalse);
    expect(await tester.runAsync(() => env.repo.getMeta(usageStatsMetaKey)), isFalse);
    await tap(tester, find.text('Allow usage statistics'));
    await settle(tester);
    expect(on(), isTrue);
  });

  testWidgets('every menu line leads somewhere', (tester) async {
    await start(tester, [_zine('Here')]);
    for (final (line, shows) in const [('Look', 'Day and night'), ('Privacy', 'You don’t need an account, and there are no ads. Making, printing and folding work in flight mode.'), ('About', 'Open source licences')]) {
      await tap(tester, find.byTooltip('Menu'));
      await tap(tester, find.text(line));
      expect(find.text(shows), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await settle(tester);
    }
    await tap(tester, find.byTooltip('Menu'));
    await tap(tester, find.text('Show the tips again'));
    await settle(tester, rounds: 24);
    expect(find.byKey(const Key('tip')), findsOneWidget);
    await tap(tester, find.text('Turn tips off'));
    expect(await tester.runAsync(() => env.repo.getMeta(tipsMetaKey)), hasLength(Tip.values.length));
  });

  group('new zine', () {
    testWidgets('empty pages: a booklet opens in the editor, back goes home', (tester) async {
      await start(tester, [_zine('Old')]);
      await tapKey(tester, 'new-zine');
      await tapKey(tester, 'empty-pages');
      await tap(tester, find.text('Booklet'));
      await tap(tester, find.text('16'));
      await tester.enterText(find.byKey(const Key('new-title')), 'Garden diary');
      await tapKey(tester, 'create');
      expect(find.byType(EditorScreen), findsOneWidget);
      final made = (await all(tester)).firstWhere((z) => z.name != 'Old');
      expect((made.name, made.format, made.pageCount, made.pages.first.title), ('Garden diary', ZineFormat.booklet, 16, 'Garden diary'));
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(EditorScreen), findsNothing);
    });

    testWidgets('a starter keeps its drawings as photos of its own', (tester) async {
      await start(tester);
      await tap(tester, find.text('Other ways to start'));
      await tapKey(tester, 'starter-poetry');
      await tapKey(tester, 'use-starter');
      await tapKey(tester, 'create');
      await until(tester, () => shown(find.byType(EditorScreen)));
      await settle(tester);
      final z = await stored(tester);
      expect(z.name, 'Small Hours');
      expect(imageIdsOf(z), hasLength(3));
      for (final id in imageIdsOf(z)) {
        expect(id, isNot(startsWith('art:')));
        expect((await tester.runAsync(() => env.services.images.infoOf(id)))?.zineId, z.id);
      }
    });

    testWidgets('from photos: a draft to change, then keep', (tester) async {
      final photo = (await tester.runAsync(() => artBytes('art:soft.3')))!;
      pickPhotos = (limit) async => [photo, photo, photo];
      await start(tester);
      await tap(tester, find.text('Make one from my photos'));
      await until(tester, () => shown(find.text('Your draft')));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('draft-title')), 'Walks');
      await tap(tester, find.text('Title only'));
      await tap(tester, find.text('White border'));
      await tapKey(tester, 'keep-draft', rounds: 30);
      expect(find.byType(EditorScreen), findsOneWidget);
      final z = await stored(tester);
      expect((z.name, z.isFullBleed, imageIdsOf(z).length), ('Walks', false, 3));
      expect(z.pages.expand((p) => p.items), isEmpty);
    });

    testWidgets('leaving a draft throws its photos away', (tester) async {
      final photo = (await tester.runAsync(() => artBytes('art:soft.3')))!;
      pickPhotos = (limit) async => [photo];
      await start(tester);
      await tap(tester, find.text('Make one from my photos'));
      await until(tester, () => shown(find.text('Your draft')));
      await settle(tester);
      expect(await tester.runAsync(() => env.services.db.select(env.services.db.photos).get()), hasLength(1));
      await tap(tester, find.byTooltip('Back'));
      await settle(tester, rounds: 20);
      expect(await tester.runAsync(() => env.services.db.select(env.services.db.photos).get()), isEmpty);
      expect(await all(tester), isEmpty);
    });
  });

  group('editor', () {
    Future<void> open(WidgetTester tester, Zine z) async {
      await start(tester, [z]);
      await tapKey(tester, 'edit-centre');
      expect(find.byType(EditorScreen), findsOneWidget);
    }

    testWidgets('a caption saves, undo and redo restore it', (tester) async {
      await open(tester, _zine('Undo me'));
      await tapKey(tester, 'next-spread', rounds: 20);
      // Tapping the empty caption opens it for writing.
      await tester.tap(page(3));
      await settle(tester);
      await tester.enterText(find.byKey(const Key('field-caption')), 'Hello there');
      expect((await stored(tester)).pages[2].caption, 'Hello there');
      await tapKey(tester, 'undo');
      expect((await stored(tester)).pages[2].caption, '');
      await tapKey(tester, 'redo');
      expect((await stored(tester)).pages[2].caption, 'Hello there');
      expect(find.text('Hello there'), findsOneWidget); // the field followed
    });

    testWidgets('a text box can be added, dragged, snapped to the centre and undone (#93)', (tester) async {
      await open(tester, _zine('Boxes'));
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-add-item-text');
      await tester.enterText(find.byKey(const Key('item-text')), 'Extra');
      final added = (await stored(tester)).pages.first.items.single;
      expect(added.text, 'Extra');
      await tapKey(tester, 'tray-done');
      final r = tester.getRect(page(1));
      final drag = await tester.startGesture(r.topLeft + Offset((added.x + added.w / 2) * r.width, (added.y + added.h / 2) * r.height));
      await drag.moveBy(const Offset(0, 24)); // wins the gesture; the drag starts from there
      await drag.moveBy(const Offset(3, 40));
      await tester.pump();
      expect(find.byKey(const Key('snap-guides')), findsOneWidget);
      await drag.up();
      final dropped = (await stored(tester)).pages.first.items.single;
      expect(dropped.y, greaterThan(added.y));
      expect(dropped.x + dropped.w / 2, closeTo(0.5, 1e-9));
      expect(page(1), findsOneWidget); // the page did not turn
      await tapKey(tester, 'undo');
      expect((await stored(tester)).pages.first.items.single.y, added.y);
    });

    testWidgets('a box has its own tools: font, colour, place, copy, remove', (tester) async {
      await open(tester, _zine('Tools'));
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-add-item-text');
      await tester.enterText(find.byKey(const Key('item-text')), 'Mine');
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-font');
      await tapKey(tester, 'font-serif');
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-colour');
      await tapKey(tester, 'item-color-red');
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-place');
      await tap(tester, find.text('Can go past it'));
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-rotate');
      final it = (await stored(tester)).pages.first.items.single;
      expect((it.font, it.color.name, it.unbound, it.rotation), (FontId.serif, 'red', true, 90));
      await tapKey(tester, 'tool-copy');
      expect((await stored(tester)).pages.first.items, hasLength(2));
      await tapKey(tester, 'tool-remove');
      expect((await stored(tester)).pages.first.items.single.id, it.id);
    });

    testWidgets('the drawer follows what was tapped, back closes one thing at a time (#122)', (tester) async {
      await open(tester, _zine('Tap me'));
      final r = tester.getRect(page(1));
      Future<void> tapPage(double fx, double fy) async {
        await tester.tapAt(r.topLeft + Offset(r.width * fx, r.height * fy));
        await settle(tester);
      }

      await tapPage(0.5, 0.88); // the title
      expect(find.byKey(const Key('tool-titleStyle')), findsOneWidget);
      await tapPage(0.5, 0.88); // again: write
      expect(find.byKey(const Key('style-title-bold')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byKey(const Key('style-title-bold')), findsNothing);
      expect(find.byKey(const Key('tool-titleStyle')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byType(EditorScreen), findsNothing);
    });

    testWidgets('an empty photo space asks for a photo, and the photo tools work on it', (tester) async {
      final photo = (await tester.runAsync(() => artBytes('art:soft.3')))!;
      pickPhotoBytes = () async => photo;
      await open(tester, _zine('Photo'));
      final r = tester.getRect(page(1));
      await tester.tapAt(r.topLeft + Offset(r.width * 0.5, r.height * 0.3));
      await settle(tester, rounds: 40);
      expect((await stored(tester)).pages.first.photo, isNotNull);
      await tapKey(tester, 'tool-rotate');
      await tapKey(tester, 'tool-fit');
      await tap(tester, find.text('Shows all of it'));
      final p = (await stored(tester)).pages.first.photo!;
      expect((p.quarter, p.mode), (1, PhotoMode.fit));
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-crop');
      await tap(tester, find.text('Start over'));
      expect((await stored(tester)).pages.first.photo!.quarter, 0);
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-remove');
      expect((await stored(tester)).pages.first.photo, isNull);
    });

    testWidgets('a swipe on a photo turns the page; after a tap a drag moves it', (tester) async {
      final photo = (await tester.runAsync(() => artBytes('art:soft.3')))!;
      final z = _zine('Swipe or move');
      final rec = (await tester.runAsync(() => env.services.importer.importBytes(photo, z.id)))!;
      await tester.runAsync(() => env.services.images.putImage(rec));
      await tester.runAsync(() => env.services.previews.load([rec.id]));
      await open(tester, z.copyWith(pages: [z.pages.first.copyWith(photo: newPhoto(rec.id).copyWith(zoom: 2)), ...z.pages.skip(1)]));
      final on = tester.getRect(page(1)).topLeft + Offset(tester.getRect(page(1)).width * 0.5, tester.getRect(page(1)).height * 0.35);
      expect(find.text('Tap the photo to move it. Swipe to turn the page.'), findsOneWidget);
      await tester.dragFrom(on, const Offset(-160, 0));
      await settle(tester, rounds: 20);
      expect(page(2), findsOneWidget);
      expect((await stored(tester)).pages.first.photo!.panX, 0);
      await tapKey(tester, 'prev-spread', rounds: 20);
      await tester.tapAt(on);
      await settle(tester);
      expect(find.byKey(const Key('photo-picked')), findsOneWidget);
      await tester.dragFrom(on, const Offset(-60, 0));
      await settle(tester, rounds: 20);
      expect(page(1), findsOneWidget);
      expect((await stored(tester)).pages.first.photo!.panX, lessThan(0));
      // Another tab lets go of it.
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tab-page');
      expect(find.byKey(const Key('photo-picked')), findsNothing);
    });

    testWidgets('a box is moved only after a tap; before that a swipe turns the page', (tester) async {
      final z = _zine('Box');
      const box = PageItem(id: 'b', kind: ItemKind.text, x: 0.2, y: 0.3, w: 0.6, h: 0.2, text: 'Hi');
      await open(tester, z.copyWith(pages: [z.pages.first.copyWith(items: [box]), ...z.pages.skip(1)]));
      final r = tester.getRect(page(1));
      final on = r.topLeft + Offset(r.width * 0.5, r.height * 0.4);
      await tester.dragFrom(on, const Offset(-160, 0));
      await settle(tester, rounds: 20);
      expect(page(2), findsOneWidget);
      expect((await stored(tester)).pages.first.items.single.x, 0.2);
    });

    testWidgets('undo is still there after going home, until the zine changes elsewhere', (tester) async {
      await open(tester, _zine('Keep undo'));
      await tapKey(tester, 'tool-caption');
      await tester.enterText(find.byKey(const Key('item-text')), 'Mine');
      await tapKey(tester, 'tray-done');
      expect((await stored(tester)).pages.first.items, hasLength(1));
      await tap(tester, find.byTooltip('Back'));
      if (find.byType(EditorScreen).evaluate().isNotEmpty) await tap(tester, find.byTooltip('Back'));
      await settle(tester, rounds: 20);
      await tapKey(tester, 'edit-centre');
      await tapKey(tester, 'undo');
      await tapKey(tester, 'undo');
      expect((await stored(tester)).pages.first.items, isEmpty);
      await tap(tester, find.byTooltip('Back'));
      await settle(tester, rounds: 20);
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Rename'));
      await tester.enterText(find.byType(TextField), 'Other');
      await tap(tester, find.text('Rename').last);
      await tapKey(tester, 'edit-centre');
      await tapKey(tester, 'undo');
      expect((await stored(tester)).name, 'Other'); // nothing to undo
    });

    testWidgets('the book keeps its size between a cover and a spread, also with large text', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester, _zine('Steady'));
      // The text that only holds the row's height open is for no one.
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.semantics.byLabel('Show both pages'), findsNothing);
      await tester.tapAt(tester.getCenter(find.text('Show both pages', skipOffstage: false)));
      await settle(tester);
      expect(find.semantics.byLabel(RegExp('Spread')), findsOne);
      semantics.dispose();
      expect(find.text('Zoom in'), findsNothing);
      final cover = tester.getRect(page(1));
      final button = tester.getRect(find.byKey(const Key('next-spread')));
      await tapKey(tester, 'next-spread', rounds: 20);
      expect(tester.getRect(page(2)).top, cover.top);
      expect(tester.getSize(page(2)), cover.size);
      expect(tester.getRect(find.byKey(const Key('next-spread'))), button);
    });

    testWidgets('swiping turns to the next and previous spread', (tester) async {
      await open(tester, _zine('Swipe me'));
      expect(page(1), findsOneWidget);
      final middle = tester.getCenter(page(1));
      await tester.dragFrom(middle + const Offset(120, 0), const Offset(-260, 0));
      await settle(tester, rounds: 20);
      expect(page(2), findsOneWidget);
      expect(page(1), findsNothing);
      await tester.dragFrom(middle - const Offset(120, 0), const Offset(260, 0));
      await settle(tester, rounds: 20);
      expect(page(1), findsOneWidget);
    });

    testWidgets('typing keeps the field focused and the page in view (#63, #74)', (tester) async {
      await open(tester, _zine('Type here'));
      await tapKey(tester, 'tab-text');
      await tapKey(tester, 'write');
      tester.view.viewInsets = const FakeViewPadding(bottom: 900);
      addTearDown(tester.view.resetViewInsets);
      await settle(tester);
      final field = find.descendant(of: find.byKey(const Key('field-title')), matching: find.byType(EditableText));
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
      await tester.enterText(find.byKey(const Key('field-title')), 'Still typing');
      await settle(tester);
      expect(tester.getRect(page(1)).height, greaterThan(80));
      expect(find.byKey(const Key('next-spread')), findsNothing);
      expect((await stored(tester)).name, 'Still typing');
    });

    testWidgets('covers are drawn at the spread page size, no rescale on a turn (#77)', (tester) async {
      await open(tester, _zine('Same size'));
      final cover = tester.getSize(page(1));
      await tapKey(tester, 'next-spread', rounds: 20);
      expect(tester.getSize(page(2)), cover);
      await tap(tester, find.text('Zoom in'), rounds: 20);
      expect(tester.getSize(page(2)).width, greaterThan(cover.width * 1.2));
    });

    testWidgets('on its side the book is left and the tools right', (tester) async {
      await start(tester, [_zine('Sideways')]);
      await tapKey(tester, 'edit-centre');
      tester.view.physicalSize = const Size(2340, 1080);
      tester.view.devicePixelRatio = 2.75;
      await settle(tester, rounds: 20);
      expect(tester.takeException(), isNull);
      final dock = tester.getRect(find.byKey(const Key('dock')));
      expect(tester.getRect(page(1)).right, lessThanOrEqualTo(dock.left + 1));
      expect(dock.left, greaterThan(2340 / 2.75 / 2));
    });

    testWidgets('page, zine and back cover choices', (tester) async {
      await open(tester, _zine('Choices'));
      await tapKey(tester, 'next-spread', rounds: 20);
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-layout');
      await tap(tester, find.text('Words'));
      await tap(tester, find.text('A full page'));
      var z = await stored(tester);
      expect((pageRole(z, 2).name, z.pages[1].textMode), ('text', TextMode.full));
      await tapKey(tester, 'tray-done');
      for (var i = 0; i < 3; i++) {
        await tapKey(tester, 'next-spread', rounds: 20);
      }
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-layout');
      await tap(tester, find.text('Photo').last);
      await tap(tester, find.text('Full page'));
      z = await stored(tester);
      expect((pageRole(z, 8).name, z.pageFullBleed(8), z.pageFullBleed(1)), ('photo', true, false));
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tab-zine');
      await tapKey(tester, 'tool-paper');
      await tap(tester, find.text('Letter'));
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tool-background');
      await tap(tester, find.text('Dots'));
      z = await stored(tester);
      expect((z.paper, zineBackground(z).pattern), (Paper.letter, PatternKey.dots));
    });

    testWidgets('a page takes several photos, and one across both pages (#230)', (tester) async {
      final photo = (await tester.runAsync(() => artBytes('art:soft.3')))!;
      pickPhotoBytes = () async => photo;
      await open(tester, _zine('Layouts'));
      await tapKey(tester, 'next-spread', rounds: 20);
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-layout');
      await tapKey(tester, 'style-stacked');
      await tapKey(tester, 'tray-done');
      // The lower half asks for its own photo.
      final r = tester.getRect(page(2));
      await tester.tapAt(r.topLeft + Offset(r.width * 0.5, r.height * 0.75));
      await settle(tester, rounds: 40);
      var z = await stored(tester);
      expect((z.pages[1].photo, companionsOf(z.pages[1]).single.photo != null), (null, true));
      expect(find.byKey(const Key('tool-place')), findsNothing); // its place is the layout's
      await tester.dragFrom(r.topLeft + Offset(r.width * 0.5, r.height * 0.75), const Offset(0, -40));
      await settle(tester);
      expect(companionsOf((await stored(tester)).pages[1]).single.photo!.panY, lessThan(0));
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-layout');
      await tapKey(tester, 'style-across');
      expect(find.text('Editing pages 2 and 3'), findsOneWidget);
      z = await stored(tester);
      expect(z.pages[2].photo!.imageId, z.pages[1].photo!.imageId);
    });

    testWidgets('a photo gets a look, and all of them one look with undo (#230)', (tester) async {
      final photo = (await tester.runAsync(() => artBytes('art:soft.3')))!;
      pickPhotoBytes = () async => photo;
      await open(tester, _zine('Looks'));
      await tapKey(tester, 'tool-add-photo', rounds: 40);
      await tapKey(tester, 'tool-look');
      await tapKey(tester, 'look-riso');
      await tapKey(tester, 'inks-2');
      var look = (await stored(tester)).pages.first.photo!.look;
      expect((look.look, look.inks), (PhotoLook.riso, 2));
      await tapKey(tester, 'tray-done');
      await tapKey(tester, 'tab-zine');
      await tapKey(tester, 'tool-oneLook');
      await tapKey(tester, 'look-bw');
      await tapKey(tester, 'one-look-apply');
      expect((await stored(tester)).pages.first.photo!.look.look, PhotoLook.bw);
      await tap(tester, find.text('Undo'));
      look = (await stored(tester)).pages.first.photo!.look;
      expect(look.look, PhotoLook.riso);
    });

    testWidgets('a sticker is added, dragged and coloured, then let go (#230)', (tester) async {
      await open(tester, _zine('Stickers'));
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-stickers');
      await tapKey(tester, 'sticker-tape-pink');
      await tapKey(tester, 'tray-done');
      final s = (await stored(tester)).pages.first.stickers.single;
      final r = tester.getRect(page(1));
      final on = r.topLeft + Offset((s.x + s.w / 2) * r.width, (s.y + s.h / 2) * r.height);
      await tester.dragFrom(on, const Offset(-90, 60));
      await settle(tester);
      expect(page(1), findsOneWidget); // the page did not turn
      await tapKey(tester, 'tool-stickerColour');
      await tapKey(tester, 'color-0b4a3e');
      final now = (await stored(tester)).pages.first.stickers.single;
      expect((now.x < s.x, now.y > s.y, now.color), (true, true, '#0b4a3e'));
      await tapKey(tester, 'tray-done');
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.byKey(const Key('sticker-frame')), findsNothing);
      expect(find.byType(EditorScreen), findsOneWidget);
    });

    testWidgets('a finger draws on the page and the eraser rubs it out (#230)', (tester) async {
      await open(tester, _zine('Drawing'));
      await tapKey(tester, 'tab-page');
      await tapKey(tester, 'tool-draw', rounds: 20);
      await tester.tap(find.text('Marker'));
      await settle(tester);
      final r = tester.getRect(page(1));
      Future<void> across() async {
        final g = await tester.startGesture(r.center - const Offset(80, 0));
        for (var i = 0; i < 8; i++) {
          await g.moveBy(const Offset(20, 0));
        }
        await g.up();
        await settle(tester);
      }

      await across();
      final line = (await stored(tester)).pages.first.drawing.single;
      expect((line.tool, line.points.length), (StrokeTool.marker, 18));
      expect(page(1), findsOneWidget); // the page did not turn
      await tester.tap(find.text('Eraser'));
      await settle(tester);
      await across();
      expect((await stored(tester)).pages.first.drawing, isEmpty);
      await tapKey(tester, 'undo');
      expect((await stored(tester)).pages.first.drawing, hasLength(1));
    });

    testWidgets('pages change order in the grid, as one undo step', (tester) async {
      final z = _zine('Order');
      await open(tester, z.copyWith(pages: [for (final (i, p) in z.pages.indexed) p.copyWith(caption: 'p${i + 1}')]));
      await tapKey(tester, 'tab-zine');
      await tapKey(tester, 'tool-pages');
      final from = tester.getCenter(find.byKey(const ValueKey('grid-2')));
      final hold = await tester.startGesture(from);
      await tester.pump(const Duration(milliseconds: 300));
      await hold.moveTo(tester.getCenter(find.byKey(const ValueKey('grid-4'))));
      await tester.pump();
      await hold.up();
      await settle(tester);
      expect([for (final p in (await stored(tester)).pages) p.caption], ['p1', 'p3', 'p4', 'p2', 'p5', 'p6', 'p7', 'p8']);
      await tap(tester, find.text('Done'));
      await tapKey(tester, 'undo');
      expect([for (final p in (await stored(tester)).pages) p.caption], [for (var i = 1; i <= 8; i++) 'p$i']);
    });
  });

  testWidgets('the preview turns pages and has a way to everything', (tester) async {
    await start(tester, [_zine('Flip')]);
    await tester.tap(find.byKey(const Key('carousel')));
    await settle(tester);
    expect(find.text('Front cover of 8', findRichText: true), findsOneWidget);
    final book = tester.getRect(find.byKey(const Key('book')));
    await tester.tapAt(book.centerRight - const Offset(30, 0));
    await settle(tester, rounds: 24);
    expect(find.text('Pages 2 and 3 of 8', findRichText: true), findsOneWidget);
    await tap(tester, find.text('Edit'));
    expect(page(2), findsOneWidget);
  });

  group('print or share', () {
    Future<void> toExport(WidgetTester tester, Zine z) async {
      await start(tester, [z]);
      await tap(tester, find.byTooltip('Print or share'));
      await tapKey(tester, 'check-next');
      expect(find.byType(ExportScreen), findsOneWidget);
    }

    testWidgets('the check names empty pages and opens the editor there', (tester) async {
      await start(tester, [_zine('Bare')]);
      await tap(tester, find.byTooltip('Print or share'));
      expect(find.text('2 things to look at'), findsOneWidget);
      expect(find.text('Pages 2 to 7 are empty'), findsOneWidget);
      await tap(tester, find.text('Fill').last);
      expect(find.byType(EditorScreen), findsOneWidget);
      expect(page(2), findsOneWidget);
    });

    testWidgets('print hands the PDF over, then helps to fold and marks it printed', (tester) async {
      await toExport(tester, _zine('Print me', format: ZineFormat.booklet));
      await tapKey(tester, 'export-print');
      await tap(tester, find.text('Yes, by itself'));
      await until(tester, () => env.saver.printed.isNotEmpty);
      await settle(tester);
      final job = env.saver.printed.single;
      expect((job.paper, job.twoSided), ('a4', true));
      expect(String.fromCharCodes(job.bytes.take(5)), '%PDF-');
      await tap(tester, find.text('Yes, help me fold it'));
      expect(await tester.runAsync(() => env.repo.getMeta('printed')), hasLength(1));
      await tap(tester, find.text('It is folded'));
      expect(find.byType(FoldedScreen), findsOneWidget);
      // A photo of the real thing takes the cover's place.
      final photo = (await tester.runAsync(() => artBytes('art:street.kite.sky')))!;
      takePhotoBytes = () async => photo;
      await tapKey(tester, 'shelf-photo');
      await until(tester, () => shown(find.byType(HomeScreen)) && !shown(find.byType(FoldedScreen)));
      await settle(tester);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.text('Printed'), findsOneWidget);
      expect(await tester.runAsync(() => env.repo.getMeta('shelfPhotos')), hasLength(1));
      await tester.pump(const Duration(seconds: 4)); // the message goes
      await settle(tester);
      await tap(tester, find.byTooltip('More'));
      await tap(tester, find.text('Show the drawn cover again'));
      expect(await tester.runAsync(() => env.repo.getMeta('shelfPhotos')), isEmpty);
    });

    testWidgets('share and save send the same file; the test sheet is its own', (tester) async {
      await toExport(tester, _zine('Parity'));
      await tapKey(tester, 'way-file');
      await tap(tester, find.text('JPEG'));
      await tapKey(tester, 'export-share');
      await until(tester, () => env.saver.shared.isNotEmpty);
      final shared = env.saver.shared.single.single;
      // A mini-zine's JPEG is the one printable sheet, not a zip of pages.
      expect(shared.name, 'parity-a4.jpg');
      expect(shared.bytes.take(2), [0xFF, 0xD8]);
      await tapKey(tester, 'export-pdf', rounds: 20);
      expect(identical(env.saver.saved.single.$2, shared.bytes), isTrue); // not made twice
      await tapKey(tester, 'export-test');
      await until(tester, () => env.saver.saved.length == 2);
      await settle(tester);
      expect(env.saver.saved.last.$1, 'parity-fold-test-a4.pdf');
      expect(find.text('Test sheet saved'), findsOneWidget);
    });

    testWidgets('pages go out as pictures, saved or shared', (tester) async {
      await toExport(tester, _zine('Snaps'));
      await tapKey(tester, 'way-pictures');
      await tapKey(tester, 'export-pictures');
      await tester.tap(find.byKey(const ValueKey('grid-1')));
      await tester.tap(find.byKey(const ValueKey('grid-2')));
      await tester.pump();
      await tap(tester, find.text('Save 2 pictures'));
      await until(tester, () => env.saver.pictures.isNotEmpty);
      expect([for (final f in env.saver.pictures.single) f.name], ['snaps-3.jpg', 'snaps-4.jpg']);
      await tap(tester, find.text('Story'));
      await tapKey(tester, 'pictures-share');
      await until(tester, () => env.saver.shared.isNotEmpty);
      final sizes = [
        for (final f in [env.saver.pictures.single.first, env.saver.shared.single.first]) await tester.runAsync(() => _size(f.bytes)),
      ];
      expect(sizes, [const Size(1080, 1080), const Size(1080, 1920)]);
    });
  });

  testWidgets('More > Change format asks first when pages would go', (tester) async {
    final big = changeFormat(_zine('Big', format: ZineFormat.booklet), ZineFormat.booklet, 12).zine;
    // A caption on page 9, which a mini-zine has no room for.
    await start(tester, [big.copyWith(pages: [for (final (i, p) in big.pages.indexed) i == 8 ? p.copyWith(caption: 'page nine') : p])]);
    await tap(tester, find.byTooltip('More'));
    await tap(tester, find.text('Change format'));
    await tap(tester, find.text('Mini-zine'));
    await tapKey(tester, 'apply-format');
    expect(find.text('Page 9 has content and will be removed.'), findsOneWidget);
    await tap(tester, find.text('Remove and change'));
    final saved = (await all(tester)).single;
    expect((saved.format, saved.pageCount), (ZineFormat.mini, 8));
    expect(find.text('Mini-zine, 8 pages'), findsOneWidget);
  });

  testWidgets('rename dialog closes without a disposed-controller error (#62)', (tester) async {
    await start(tester);
    final ctx = tester.element(find.byType(Scaffold).first);
    final result = promptDialog(ctx, title: 'Rename zine', label: 'Name', value: 'Old');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(find.byType(TextField), 'New name');
    await tester.tap(find.text('Save'));
    await tester.pump(); // closing animation starts; the field is still on screen
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(await result, 'New name');
  });
}

Future<Size> _size(Uint8List bytes) async {
  final image = await decodeImageFromList(bytes);
  return Size(image.width.toDouble(), image.height.toDouble());
}
