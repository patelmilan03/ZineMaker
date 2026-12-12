import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/ui/editor/widgets/editor_screen.dart';
import 'package:zinemaker/ui/export/widgets/export_screen.dart';
import 'package:zinemaker/ui/new_zine/widgets/new_zine_screen.dart' show sizeNote;

import 'package:zinemaker/ui/core/zm_widgets.dart' show promptDialog;

import 'package:zinemaker/ui/core/page_canvas.dart';

import 'support/test_app.dart';

Zine _zine(String name, {ZineFormat format = ZineFormat.mini, int at = 1000}) => createZine(
      CreateZineOptions(format: format, pageCount: 8, paper: Paper.a4, name: name),
      ModelDeps(now: () => at),
    );

/// Pumps while real async work (database, files, images) completes.
Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() async => env.dispose());

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await settle(tester);
  }

  test('size note under the paper choice', () {
    expect(sizeNote(ZineFormat.booklet, 8, Paper.a4), '2 sheets of 297 × 210 mm, finished pages 148.5 × 210 mm.');
    expect(sizeNote(ZineFormat.mini, 8, Paper.letter), '1 sheet of 11 × 8.5 in, finished pages 2.8 × 4.3 in.');
  });

  testWidgets('home shows the empty state with no zines', (tester) async {
    await start(tester);
    expect(find.text('No zines yet'), findsOneWidget);
    expect(find.text('Make a zine'), findsOneWidget);
    expect(find.text('Your photos stay on your device. Nothing is uploaded.'), findsOneWidget);
  });

  testWidgets('home shows the most recently edited zine in the centre', (tester) async {
    await tester.runAsync(() async {
      await env.repo.put(_zine('First', at: 1000));
      await env.repo.put(_zine('Second', at: 2000));
    });
    await start(tester);
    expect(find.text('Second'), findsOneWidget);
    expect(find.text('8 pages · Mini-zine · A4'), findsOneWidget);
  });

  testWidgets('New zine creates a booklet and opens the editor', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('New'));
    await settle(tester);
    expect(find.text('New zine'), findsOneWidget);
    await tester.tap(find.text('Stapled booklet'));
    await tester.pump();
    expect(find.text('Create 8-page booklet'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('new-title')), 300, scrollable: find.byType(Scrollable).first);
    await tester.enterText(find.byKey(const Key('new-title')), 'Garden diary');
    await tester.tap(find.byKey(const Key('create')));
    await settle(tester);
    expect(find.byType(EditorScreen), findsOneWidget);
    final saved = await tester.runAsync(() => env.repo.all());
    expect(saved!.single.name, 'Garden diary');
    expect(saved.single.format, ZineFormat.booklet);
    expect(saved.single.pages.first.title, 'Garden diary');
  });

  testWidgets('Pro page counts ask for an upgrade on the free tier', (tester) async {
    await start(tester);
    await tester.tap(find.byTooltip('New'));
    await settle(tester);
    await tester.tap(find.text('Stapled booklet'));
    await tester.pump();
    await tester.tap(find.text('16 pages'));
    await settle(tester);
    expect(find.text('ZineMaker Pro'), findsOneWidget);
  });

  testWidgets('editor: a caption saves, undo and redo restore it', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Undo me')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    expect(find.byType(EditorScreen), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Pages 2–3'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Page 3, text page')));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('field-caption')), 'Hello there');
    await settle(tester, rounds: 20);
    var z = await tester.runAsync(() => env.repo.all());
    expect(z!.single.pages[2].caption, 'Hello there');
    await tester.tap(find.byKey(const Key('undo')));
    await settle(tester, rounds: 20);
    expect(find.text('Hello there'), findsNothing);
    z = await tester.runAsync(() => env.repo.all());
    expect(z!.single.pages[2].caption, '');
    await tester.tap(find.byKey(const Key('redo')));
    await settle(tester, rounds: 20);
    expect(find.text('Hello there'), findsWidgets);
  });

  testWidgets('editor: an extra text box can be added to the cover, dragged, snapped and undone (#93)', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Boxes')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('add-item-text')), 200, scrollable: find.descendant(of: find.byKey(const Key('item-panel')), matching: find.byType(Scrollable)).first);
    // scrollUntilVisible stops as soon as the button is built; bring it fully into view.
    await tester.ensureVisible(find.byKey(const Key('add-item-text')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('add-item-text')));
    await settle(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('item-text')), 100,
        scrollable: find.descendant(of: find.byKey(const Key('item-panel')), matching: find.byType(Scrollable)).first);
    await tester.enterText(find.byKey(const Key('item-text')), 'Extra');
    await settle(tester, rounds: 20);
    Future<List<dynamic>> items() async => (await tester.runAsync(() => env.repo.all()))!.single.pages.first.items;
    final added = (await items()).single;
    expect(added.text, 'Extra');
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(tester);
    // Drag the box itself: it moves, the page does not turn.
    final cover = find.bySemanticsLabel(RegExp(r'^Front cover, cover page'));
    await tester.drag(cover, const Offset(0, 40));
    await settle(tester, rounds: 20);
    expect((await items()).single.y, greaterThan(added.y as double));
    await tester.tap(find.byKey(const Key('undo')));
    await settle(tester, rounds: 20);
    expect((await items()).single.y, added.y);
  });

  testWidgets('editor: the panel shows what was tapped on the page (#122)', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Tap me')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    final canvas = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is PagePainter).first;
    Future<void> tapPage(double fx, double fy) async {
      final r = tester.getRect(canvas);
      await tester.tapAt(r.topLeft + Offset(r.width * fx, r.height * fy));
      await settle(tester);
    }

    await tapPage(0.5, 0.88); // the title
    expect(find.byKey(const Key('style-title-bold')), findsOneWidget);
    await tester.tap(find.byKey(const Key('panel-done')));
    await settle(tester);
    expect(find.byKey(const Key('style-title-bold')), findsNothing);
    expect(find.byKey(const Key('open-background')), findsOneWidget);
    await tester.tap(find.byKey(const Key('open-zine')));
    await settle(tester);
    expect(find.text('All pages'), findsOneWidget);
    // The system back button returns to the page view, not to the library.
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.byType(EditorScreen), findsOneWidget);
    expect(find.text('All pages'), findsNothing);
    // A new box brings its own tools; deleting it returns to the page.
    await tester.ensureVisible(find.byKey(const Key('add-item-text'), skipOffstage: false));
    await settle(tester);
    await tester.tap(find.byKey(const Key('add-item-text')));
    await settle(tester);
    expect(find.byKey(const Key('tool-colour')), findsOneWidget);
    expect(find.byKey(const Key('open-zine')), findsNothing);
    await tester.tap(find.byKey(const Key('delete-item')));
    await settle(tester);
    expect(find.byKey(const Key('open-zine')), findsOneWidget);
  });

  testWidgets('editor: swiping the stage turns to the next and previous spread', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Swipe me')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp(r'^Front cover, cover page')), findsOneWidget);
    final turn = find.byKey(const Key('editor-page-turn'));
    await tester.dragFrom(tester.getCenter(turn) + const Offset(120, 0), const Offset(-260, 0));
    await settle(tester, rounds: 20);
    expect(find.bySemanticsLabel(RegExp(r'^Page 2, [a-z]+ page')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Front cover, cover page')), findsNothing);
    await tester.dragFrom(tester.getCenter(turn) - const Offset(120, 0), const Offset(260, 0));
    await settle(tester, rounds: 20);
    expect(find.bySemanticsLabel(RegExp(r'^Front cover, cover page')), findsOneWidget);
  });

  testWidgets('editor: a text field keeps focus when the keyboard opens and the strip hides (#63)', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Type here')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    final field = find.byKey(const Key('field-title'));
    await tester.tap(field);
    await settle(tester);
    // The keyboard opens: the stage and strip leave the layout.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await settle(tester);
    final editable = tester.widget<EditableText>(find.descendant(of: find.byKey(const Key('field-title')), matching: find.byType(EditableText)));
    expect(editable.focusNode.hasFocus, isTrue);
    await tester.enterText(find.byKey(const Key('field-title')), 'Still typing');
    await settle(tester);
    expect(find.text('Still typing'), findsWidgets);
    tester.view.resetViewInsets();
  });

  testWidgets('editor: the page preview stays visible while typing (#74)', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Preview')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('field-title')));
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    await settle(tester);
    final stage = tester.getRect(find.byKey(const Key('editor-page-turn')));
    expect(stage.height, greaterThan(80));
    expect(find.bySemanticsLabel(RegExp(r'^Front cover, cover page')), findsOneWidget);
    expect(find.text('Background'), findsNothing); // non-text settings fold away while typing
    tester.view.resetViewInsets();
  });

  testWidgets('editor: covers are drawn at the spread page size, no rescale on a turn (#77)', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Same size')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    final cover = tester.getSize(find.byKey(const ValueKey('page-1')));
    await tester.tap(find.byKey(const Key('next-spread')));
    await settle(tester, rounds: 20);
    final inner = tester.getSize(find.byKey(const ValueKey('page-2')));
    expect(cover.width, closeTo(inner.width, 1));
    expect(cover.height, closeTo(inner.height, 1));
  });

  testWidgets('home: Edit sits in the button row and Export is not on the shelf', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Older', at: 1000)));
    await start(tester);
    expect(find.byKey(const Key('edit-centre')), findsOneWidget);
    expect(find.byTooltip('Edit'), findsOneWidget);
    expect(find.byTooltip('Export'), findsNothing);
  });

  testWidgets('home: landscape phone fits the carousel without cutting covers (#68)', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Wide')));
    tester.view.physicalSize = const Size(2340, 1080);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(env.app());
    await settle(tester);
    expect(tester.takeException(), isNull);
    final carousel = tester.getRect(find.byKey(const Key('carousel')));
    expect(carousel.height, greaterThan(0));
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
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(await result, 'New name');
  });

  testWidgets('editor: landscape puts the preview left and the controls right', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Sideways')));
    await start(tester);
    tester.view.physicalSize = const Size(2340, 1080);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    final stage = tester.getRect(find.byKey(const Key('editor-page-turn')));
    final undo = tester.getRect(find.byKey(const Key('undo')));
    final panel = tester.getRect(find.text('Front cover').last);
    expect(stage.right, lessThanOrEqualTo(panel.left + 1));
    expect(stage.top, greaterThan(undo.bottom - 1));
    expect(panel.left, greaterThan(2340 / 2.75 / 2)); // controls in the right-hand column
  });

  testWidgets('export makes a fold test sheet and hands it to Save', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Print me')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    await tester.tap(find.byTooltip('Export'));
    await settle(tester);
    expect(find.byType(ExportScreen), findsOneWidget);
    expect(find.text('One side · cut the dashed line'), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('export-test')), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.byKey(const Key('export-test')));
    await settle(tester, rounds: 60);
    expect(env.saver.saved, hasLength(1));
    final (name, bytes) = env.saver.saved.single;
    expect(name, endsWith('.pdf'));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(find.text('Test sheet saved'), findsOneWidget);
  });

  testWidgets('More > Change format turns a booklet into a mini-zine, asking first when pages would go', (tester) async {
    final z = _zine('Big', format: ZineFormat.booklet);
    // A 12-page booklet with a caption on page 9, which a mini-zine has no room for.
    await tester.runAsync(() => env.repo.put(changeFormat(z, ZineFormat.booklet, 12).zine.copyWith(
          pages: [
            for (final (i, p) in changeFormat(z, ZineFormat.booklet, 12).zine.pages.indexed)
              i == 8 ? p.copyWith(caption: 'page nine') : p,
          ],
        )));
    await start(tester);
    await tester.tap(find.byTooltip('More'));
    await settle(tester);
    await tester.tap(find.text('Change format'));
    await settle(tester);
    await tester.tap(find.text('Mini-zine'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('apply-format')));
    await settle(tester);
    expect(find.text('Some pages won’t fit'), findsOneWidget);
    expect(find.text('Page 9 has content and will be removed.'), findsOneWidget);
    await tester.tap(find.text('Remove and change'));
    await settle(tester);
    final saved = (await tester.runAsync(() => env.repo.all()))!.single;
    expect(saved.format, ZineFormat.mini);
    expect(saved.pageCount, 8);
    expect(find.text('8 pages · Mini-zine · A4'), findsOneWidget);
  });

  testWidgets('editor: back cover takes a photo; a box gets a font and colour; export makes JPEG pictures', (tester) async {
    await tester.runAsync(() => env.repo.put(_zine('Parity')));
    await start(tester);
    await tester.tap(find.byKey(const Key('edit-centre')));
    await settle(tester);
    Future<Zine> stored() async => (await tester.runAsync(() => env.repo.all()))!.single;
    Finder panel() => find.descendant(of: find.byKey(const Key('item-panel')), matching: find.byType(Scrollable)).first;
    Future<void> tapInPanel(Finder f) async {
      await tester.scrollUntilVisible(f, 100, scrollable: panel());
      await tester.ensureVisible(f);
      await settle(tester);
      await tester.tap(f);
      await settle(tester, rounds: 20);
    }

    await tapInPanel(find.byKey(const Key('add-item-text')));
    await tester.tap(find.byKey(const Key('tool-colour')));
    await settle(tester);
    await tapInPanel(find.byKey(const Key('item-color-red')));
    await tester.tap(find.byKey(const Key('tool-position')));
    await settle(tester);
    await tapInPanel(find.text('Can go past the edge'));
    var item = (await stored()).pages.first.items.single;
    expect([item.color.name, item.unbound], ['red', true]);

    // Dragging the box near the page's centre line snaps it there, with a guide.
    final canvas = find.byWidgetPredicate((w) => w is CustomPaint && w.painter is PagePainter).first;
    final page1 = tester.getRect(canvas);
    final from = page1.topLeft + Offset((item.x + item.w / 2) * page1.width, (item.y + item.h / 2) * page1.height);
    final drag = await tester.startGesture(from);
    // The first move only wins the gesture (the drag starts from there).
    await drag.moveBy(const Offset(0, 24));
    await drag.moveBy(const Offset(4, 3));
    await tester.pump();
    expect(find.byKey(const Key('snap-guides')), findsOneWidget);
    await drag.up();
    await settle(tester);
    expect(find.byKey(const Key('snap-guides')), findsNothing);
    final dropped = (await stored()).pages.first.items.single;
    expect(dropped.x + dropped.w / 2, closeTo(0.5, 1e-9));

    // To the last spread, then turn the back cover into a photo page.
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.byKey(const Key('next-spread')));
      await settle(tester);
    }
    await tapInPanel(find.text('Photo'));
    expect(pageRole(await stored(), 8).name, 'photo');
    await tapInPanel(find.text('Full page'));
    expect((await stored()).pageFullBleed(8), isTrue);
    expect((await stored()).pageFullBleed(1), isFalse);
    await tapInPanel(find.byKey(const Key('bleed-all')));
    expect((await stored()).pageFullBleed(1), isTrue);

    await tester.tap(find.byTooltip('Export'));
    await settle(tester);
    final page = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('JPEG'), 300, scrollable: page);
    await tester.ensureVisible(find.text('JPEG'));
    await settle(tester);
    await tester.tap(find.text('JPEG'));
    await settle(tester);
    expect(find.byKey(const Key('export-test')), findsNothing);
    await tester.scrollUntilVisible(find.byKey(const Key('export-pdf')), 100, scrollable: page);
    await tester.ensureVisible(find.byKey(const Key('export-pdf')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('export-pdf')));
    await settle(tester, rounds: 200);
    final (name, bytes) = env.saver.saved.single;
    // A mini-zine's JPEG is the one printable sheet, not a zip of pages.
    expect(name, 'parity-a4.jpg');
    expect(bytes.take(2), [0xFF, 0xD8]);
  });
}
