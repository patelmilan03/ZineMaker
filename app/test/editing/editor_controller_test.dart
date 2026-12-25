import 'dart:io';
import 'dart:typed_data';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/db/app_database.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/decor.dart';
import 'package:zinemaker/domain/core/layout.dart';
import 'package:zinemaker/domain/core/looks.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/core/rich_text.dart';
import 'package:zinemaker/platform/images/images.dart';
import 'package:zinemaker/ui/editor/view_models/editor_controller.dart';

import '../data/support/host_sqlite.dart';

Zine _booklet() => createZine(
      const CreateZineOptions(format: ZineFormat.booklet, pageCount: 8, paper: Paper.a4, name: 'Hello'),
      ModelDeps(now: () => 1000, newId: () => 'z1'),
    );

ImageRecord _img(String id) => ImageRecord(
      id: id,
      zineId: 'z1',
      bytes: Uint8List(1),
      preview: Uint8List(1),
      w: 3000,
      h: 2000,
      pw: 1600,
      ph: 1067,
      createdAt: 1,
    );

void main() {
  late AppDatabase db;
  late Directory dir;
  late ZineRepository repo;
  late DateTime now;

  setUp(() async {
    db = memoryDatabase();
    dir = await tempDir();
    repo = ZineRepository(db, FileImageStore(db, dir));
    now = DateTime(2026);
    await repo.put(_booklet());
  });

  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  EditorController make([Zine? z]) => EditorController(
        zine: z ?? _booklet(),
        repo: repo,
        clock: () => now,
        imageSize: (_) => (w: 1600.0, h: 1067.0),
      );

  group('text', () {
    test('bold, alignment and font are stored and carried while typing', () {
      final c = make()..select(3);
      c.setText(TextField.caption, 'Hello world');
      expect(c.zine.pages[2].textStyle, isNull); // plain text stores nothing new
      expect(c.toggleTextMark(TextField.caption, 2, 2, MarkFlag.bold), isTrue);
      expect(c.zine.pages[2].textStyle!.marksFor(TextPart.caption), [const Mark(0, 5, bold: true)]);
      expect(c.hasTextMark(TextField.caption, 0, 5, MarkFlag.bold), isTrue);
      c.setText(TextField.caption, 'Hellooo world');
      expect(c.zine.pages[2].textStyle!.marksFor(TextPart.caption), [const Mark(0, 7, bold: true)]);
      expect(c.setTextAlign(BlockAlign.justify, BlockAlign.left), isTrue);
      expect(c.setTextFont(FontId.serif), isTrue);
      expect(c.zine.pages[2].toJson()['textStyle'], {
        'align': 'justify',
        'font': 'serif',
        'marks': {
          'caption': [
            {'start': 0, 'end': 7, 'bold': true},
          ],
        },
      });
      c.toggleTextMark(TextField.caption, 0, 7, MarkFlag.bold);
      c.setTextAlign(BlockAlign.left, BlockAlign.left);
      c.setTextFont(FontId.mono);
      expect(c.zine.pages[2].textStyle, isNull);
    });

    test('typing a caption is one undo step', () {
      final c = make()..select(3); // text page in photo-left layout
      expect(pageRole(c.zine, 3), PageRole.text);
      c.setText(TextField.caption, 'H');
      now = now.add(const Duration(milliseconds: 300));
      c.setText(TextField.caption, 'Hi');
      now = now.add(const Duration(milliseconds: 300));
      c.setText(TextField.caption, 'Hi!');
      expect(c.zine.pages[2].caption, 'Hi!');
      c.undo();
      expect(c.zine.pages[2].caption, '');
      expect(c.canUndo, isFalse);
      c.redo();
      expect(c.zine.pages[2].caption, 'Hi!');
    });

    test('changing page ends the typing run', () {
      final c = make()..select(3);
      c.setText(TextField.caption, 'a');
      c.select(5);
      c.select(3);
      c.setText(TextField.caption, 'ab');
      c.undo();
      expect(c.zine.pages[2].caption, 'a');
    });

    test('text that would not fit is refused', () {
      final c = make()..select(3);
      c.setTextMode(TextMode.full);
      final long = List.filled(600, 'W').join();
      // a mini page fits ~600 characters on A4; a booklet page is larger, so
      // overflow it with line breaks instead
      final r = c.setText(TextField.body, '${List.filled(80, 'line').join('\n')}$long');
      expect(r, TextEditResult.full);
      expect(c.zine.pages[2].body, '');
    });

    test('characters the print font lacks are removed and reported', () {
      final c = make()..select(3);
      final r = c.setText(TextField.caption, 'hi 😀');
      expect(r, TextEditResult.charsRemoved);
      expect(c.zine.pages[2].caption, 'hi ');
    });

    test('the cover title renames a linked zine, not a renamed one', () {
      final c = make()..select(1);
      c.setText(TextField.title, 'New title');
      expect(c.zine.name, 'New title');
      c.rename('My zine');
      c.setText(TextField.title, 'Other');
      expect(c.zine.name, 'My zine');
    });

    test('limits cut text at the configured length', () {
      final c = make()..select(8);
      c.setBackMode(BackMode.text);
      c.setText(TextField.backText, List.filled(200, 'a').join());
      expect(c.zine.pages[7].backText.length, textLimits.back);
    });
  });

  group('title colour follows the cover photo (#249)', () {
    late int shade; // grey level of the photo behind the title
    late int checks;
    EditorController cover() {
      shade = 255;
      checks = 0;
      final z = _booklet().withFullBleed(true).copyWith(titleStyle: TitleStyle.white);
      return EditorController(
        zine: z,
        repo: repo,
        clock: () => now,
        imageSize: (_) => (w: 1600.0, h: 1067.0),
        pixelsUnderTitle: (_) async {
          checks++;
          return [shade, shade, shade, 255];
        },
      );
    }

    test('black on a light photo, white on a dark one, in one undo step', () async {
      final c = cover();
      c.setPhoto(1, 'light');
      await pumpEventQueue();
      expect(c.zine.titleInk, TitleInk.black);
      shade = 0;
      c.setPhoto(1, 'dark');
      await pumpEventQueue();
      expect(c.zine.titleInkOrDefault, TitleInk.white);
      c.undo();
      expect(c.zine.pages.first.photo!.imageId, 'light');
      expect(c.zine.titleInk, TitleInk.black);
      c.undo();
      expect(c.zine.pages.first.photo, isNull);
      expect(c.canUndo, isFalse);
    });

    test('a colour picked by hand stays until Auto is chosen again', () async {
      final c = cover();
      c.setTitleInk(TitleInk.white);
      c.setPhoto(1, 'light');
      await pumpEventQueue();
      expect(c.zine.titleInkOrDefault, TitleInk.white);
      expect(checks, 0);
      c.setTitleInk(null);
      await pumpEventQueue();
      expect(c.zine.titleInk, TitleInk.black);
      expect(c.zine.titleInkFixed, isNull);
    });

    test('typing or changing another page does not check again', () async {
      final c = cover();
      c.setText(TextField.title, 'Hello');
      c.setPhoto(2, 'i2');
      await pumpEventQueue();
      expect(checks, 0);
    });

    test('a cover saved right away has its colour', () async {
      final c = cover();
      c.setPhoto(1, 'light');
      await c.flush();
      expect(c.zine.titleInk, TitleInk.black);
      expect(c.status, SaveStatus.saved);
    });
  });

  group('photos', () {
    test('adding a photo is undoable; its file stays until the editor closes', () async {
      await repo.images.putImage(_img('i1'));
      final c = make()..select(2);
      c.setPhoto(2, 'i1');
      expect(c.zine.pages[1].photo?.imageId, 'i1');
      c.removePhoto();
      expect(c.zine.pages[1].photo, isNull);
      expect(await repo.images.getImage('i1'), isNotNull);
      c.undo();
      expect(c.zine.pages[1].photo?.imageId, 'i1');
      c.undo();
      expect(c.zine.pages[1].photo, isNull);
      await c.close();
      expect(await repo.images.getImage('i1'), isNull, reason: 'unused when the editor closed');
    });

    test('a drag is one step and pan stays inside the photo', () {
      final c = make()..select(2);
      c.setPhoto(2, 'i1');
      c.livePhoto((p) => p.copyWith(panX: 0.2));
      c.livePhoto((p) => p.copyWith(panX: 5)); // far past the edge
      final panned = c.zine.pages[1].photo!;
      expect(panned.panX, lessThan(1));
      c.endLive();
      c.undo();
      expect(c.zine.pages[1].photo!.panX, 0);
    });

    test('rotate and reset', () {
      final c = make()..select(2);
      c.setPhoto(2, 'i1');
      c.quarterTurn(1);
      c.quarterTurn(1);
      expect(c.zine.pages[1].photo!.quarter, 2);
      c.quarterTurn(-1);
      c.quarterTurn(-1);
      c.quarterTurn(-1);
      expect(c.zine.pages[1].photo!.quarter, 3);
      c.resetPhoto();
      expect(c.zine.pages[1].photo!.quarter, 0);
    });

    test('switching Fill/Fit recentres the photo', () {
      final c = make()..select(2);
      c.setPhoto(2, 'i1');
      c.livePhoto((p) => p.copyWith(panY: 0.1));
      c.endLive();
      c.setPhotoMode(PhotoMode.fit);
      expect(c.zine.pages[1].photo!.mode, PhotoMode.fit);
      expect(c.zine.pages[1].photo!.panY, 0);
    });
  });

  group('zine-wide', () {
    test('swap moves content and is undoable', () {
      final c = make()..select(3);
      c.setText(TextField.caption, 'cap');
      c.swapLayout();
      expect(c.zine.layout, ZineLayout.textLeft);
      expect(c.zine.pages[1].caption, 'cap');
      c.undo();
      expect(c.zine.layout, ZineLayout.photoLeft);
      expect(c.zine.pages[2].caption, 'cap');
    });

    test('undo goes to the page it changed', () {
      final c = make()..select(3);
      c.setText(TextField.caption, 'cap');
      c.select(6);
      c.undo();
      expect(c.selected, 3);
    });

    test('page and zine backgrounds', () {
      final c = make()..select(2);
      c.setPageBackground(PageBackground.squares);
      expect(pageBackground(c.zine, 2).pattern, PatternKey.squares);
      c.setZineBackground(zineBackground(c.zine).copyWith(pattern: PatternKey.dots));
      expect(pageBackground(c.zine, 4).pattern, PatternKey.dots);
      c.resetPageBackgrounds();
      expect(pageBackground(c.zine, 2).pattern, PatternKey.dots);
      c.undo();
      expect(pageBackground(c.zine, 2).pattern, PatternKey.squares);
    });
  });

  group('format change', () {
    test('booklet to 12 pages and back is undoable, page stays valid', () {
      final c = make()..select(8);
      c.setBackMode(BackMode.text);
      c.setText(TextField.backText, 'end');
      final r = c.changeFormat(ZineFormat.booklet, 12);
      expect(r.lostPages, isEmpty);
      expect(c.zine.pageCount, 12);
      expect(c.zine.pages[11].backText, 'end');
      expect(c.selected, 12, reason: 'the back cover is still selected');
      c.undo();
      expect(c.zine.pageCount, 8);
      expect(c.selected, lessThanOrEqualTo(8));
      expect(c.spreadIndex, greaterThanOrEqualTo(0));
      c.redo();
      expect(c.zine.pageCount, 12);
    });

    test('to a mini-zine keeps format, selection inside the zine', () {
      final c = make()..select(5);
      c.changeFormat(ZineFormat.mini, 8);
      expect(c.zine.format, ZineFormat.mini);
      expect(c.selected, 5);
    });
  });

  group('autosave', () {
    test('saves after a quiet moment and on flush', () {
      fakeAsync((fa) {
        final c = make()..select(3);
        c.setText(TextField.caption, 'saved?');
        expect(c.status, SaveStatus.saving);
        fa.elapse(const Duration(milliseconds: autosaveMs + 50));
        fa.flushMicrotasks();
        expect(c.status, SaveStatus.saved);
      });
    });

    test('flush writes the zine to storage, undo too', () async {
      final c = make()..select(3);
      c.setText(TextField.caption, 'kept');
      await c.flush();
      expect((await repo.get('z1'))!.pages[2].caption, 'kept');
      c.undo();
      await c.flush();
      expect((await repo.get('z1'))!.pages[2].caption, '');
    });
  });

  group('styles, looks, stickers and drawing (#230)', () {
    test('a page style points at the first empty place, whose photo moves inside it', () {
      final c = make()..select(2);
      c.setPhoto(2, 'a');
      c.setStyle(PageStyle.stacked);
      expect((c.inLayout, c.photo), (true, null));
      final id = c.item!.id, box = c.item!.frac;
      c.setItemPhoto(2, id, 'b');
      c.editPhoto((p) => p.copyWith(panX: 9));
      expect(c.photo!.panX, lessThan(9)); // kept inside its place
      expect(c.item!.frac, box);
      c.removePhoto();
      expect((c.item!.id, c.photo), (id, null)); // the place stays
      c.undo();
      expect(c.item!.photo!.imageId, 'b');
    });

    test('a photo across both pages is one photo, whichever half is edited', () {
      final c = make()..select(2);
      c.setPhoto(2, 'a');
      c.setStyle(PageStyle.across);
      expect(c.photoCount, 1);
      c.select(3);
      c.editPhoto((p) => p.copyWith(zoom: 2));
      c.setPageBleed(true);
      expect((c.zine.pages[1].photo!.zoom, c.zine.pageFullBleed(2)), (2, true));
    });

    test('a new photo keeps the look, and one look for all is one step', () {
      final c = make()..select(2);
      c.setPhoto(2, 'a');
      c.setPhoto(4, 'b');
      c.select(2);
      c.setLook(const LookSettings(look: PhotoLook.halftone, dot: 0.6));
      c.setPhoto(2, 'c');
      expect((c.photo!.look.look, c.photo!.look.dot), (PhotoLook.halftone, 0.6));
      c.setLookEverywhere(const LookSettings(look: PhotoLook.bw));
      expect([c.zine.pages[1].photo!.look.look, c.zine.pages[3].photo!.look.look], everyElement(PhotoLook.bw));
      c.undo();
      expect((c.zine.pages[1].photo!.look.look, c.zine.pages[3].photo!.look.look), (PhotoLook.halftone, null));
    });

    test('a sticker is added, copied, brought to the front and removed', () {
      final c = make()..select(2);
      c.openTray(Tray.stickers);
      c.addSticker('star');
      final star = c.sticker!.id;
      expect(c.tray, Tray.stickers); // stays open for the next one
      c.addSticker('heart');
      c.selectSticker(2, star);
      c.stickerToFront();
      expect(c.page.stickers.last.id, star);
      c.copySticker();
      expect((c.page.stickers.length, c.sticker!.kind), (3, 'star'));
      c.removeSticker();
      expect((c.page.stickers.length, c.sticker), (2, null));
    });

    test('a drag of a sticker is one undo step, and back lets go of it', () {
      final c = make()..select(2);
      c.addSticker('star');
      final x = c.sticker!.x;
      c.updateSticker((s) => moveSticker(s, 0.1, 0), live: true);
      c.updateSticker((s) => moveSticker(s, 0.1, 0), live: true);
      c.endLive();
      expect(c.sticker!.x, closeTo(x + 0.2, 1e-9));
      c.undo();
      expect(c.sticker!.x, x);
      expect(c.closeOne(), isTrue);
      expect(c.sticker, isNull);
      expect(c.closeOne(), isFalse);
    });

    test('one rub of the eraser is one undo step, and drawing goes on over the next page', () {
      final c = make()..select(2);
      c.openTray(Tray.draw);
      for (final y in [0.2, 0.5]) {
        c.addStroke(2, Stroke(tool: StrokeTool.pen, color: '#141614', width: 0.01, points: [0.1, y, 0.9, y]));
      }
      expect(c.rubOut(2, 0.5, 0.35), isFalse);
      expect(c.rubOut(2, 0.5, 0.2), isTrue);
      expect(c.rubOut(2, 0.5, 0.5), isTrue);
      c.endLive();
      expect(c.page.drawing, isEmpty);
      c.undo();
      expect(c.page.drawing, hasLength(2));
      c.goSpread(2);
      expect(c.tray, Tray.draw);
    });
  });
}
