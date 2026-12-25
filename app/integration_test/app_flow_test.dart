// M6 integration flows on an Android device or emulator:
//   flutter test integration_test -d <device>
// Storage is a fresh in-memory database and a temp folder, photos come from
// a stand-in picker, and Save is captured, so the device's own zines are
// never touched. Everything else is the real app: Drift on SQLite, the
// Android JPEG encoder, the renderer and the PDF builder.

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:zinemaker/data/db/app_database.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/data/services/app_services.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/main.dart';
import 'package:zinemaker/platform/images/photo_import.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';
import '../test/support/sample_art.dart';
import 'package:zinemaker/ui/core/app_providers.dart';
import 'package:zinemaker/ui/core/tips.dart';
import 'package:zinemaker/ui/editor/widgets/editor_screen.dart';
import 'package:zinemaker/ui/editor/widgets/photo_picker.dart';
import 'package:zinemaker/ui/export/widgets/export_screen.dart';
import 'package:zinemaker/ui/export/flip_video.dart';
import 'package:zinemaker/ui/fold/widgets/tutorial_view.dart';
import 'package:zinemaker/ui/preview/widgets/preview_screen.dart';

import '../test/print/support/pdf_reader.dart';
import '../test/ui/support/test_app.dart' show FakeSaver;

Future<(AppServices, Directory, FakeSaver)> _services({bool seeded = true}) async {
  final dir = await (await getTemporaryDirectory()).createTemp('zm_it_');
  final db = AppDatabase(NativeDatabase.memory());
  const encoder = AndroidJpegEncoder();
  final saver = FakeSaver();
  final s = AppServices(
    db: db,
    repo: ZineRepository(db, FileImageStore(db, dir)),
    importer: PhotoImporter(encoder: encoder),
    saver: saver,
    encoder: encoder,
  );
  if (seeded) await s.repo.setMeta('seeded', true);
  // The one-time tips would cover the screens.
  await s.repo.setMeta(tipsMetaKey, [for (final t in Tip.values) t.name]);
  return (s, dir, saver);
}

Widget _app(AppServices s) => ProviderScope(overrides: [appServicesProvider.overrideWithValue(s)], child: const ZineMakerApp());

/// Takes the app down before its database, which its timers may still read.
Future<void> _end(WidgetTester t, AppServices s, Directory dir) async {
  await t.pumpWidget(const SizedBox());
  await s.db.close();
  await dir.delete(recursive: true);
}

/// pumpAndSettle with a cap, for screens that keep animating.
Future<void> _settle(WidgetTester t, [Duration max = const Duration(seconds: 10)]) async {
  final end = DateTime.now().add(max);
  do {
    await t.pump(const Duration(milliseconds: 100));
  } while (t.binding.hasScheduledFrame && DateTime.now().isBefore(end));
}

/// Past the fold guide's first screen, without Android's microphone question.
Future<void> _startFolding(WidgetTester t) async {
  await _waitFor(t, find.byKey(const Key('start-folding')));
  await _settle(t);
  await t.tap(find.byKey(const Key('hands-voice')));
  await _settle(t);
  await t.tap(find.byKey(const Key('start-folding')));
  await _settle(t);
}

Future<void> _waitFor(WidgetTester t, Finder f, {Duration timeout = const Duration(seconds: 60)}) async {
  final end = DateTime.now().add(timeout);
  while (f.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) throw TestFailure('Timed out waiting for $f');
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// The single stored zine once [ok] holds (autosave is debounced).
Future<Zine> _saved(WidgetTester t, AppServices s, bool Function(Zine) ok) async {
  var z = (await s.repo.all()).single;
  for (var i = 0; i < 50 && !ok(z); i++) {
    await t.pump(const Duration(milliseconds: 100));
    z = (await s.repo.all()).single;
  }
  return z;
}

/// A 3000 × 2000 test photo, like a phone picture, as PNG bytes.
Future<Uint8List> _photoBytes() async {
  final art = await generateArt(SampleStyle.sea, 3000, 2000, 7);
  final png = await art.toByteData(format: ui.ImageByteFormat.png);
  art.dispose();
  return png!.buffer.asUint8List();
}

Zine createTestMini({ZineFormat format = ZineFormat.mini, String name = 'Fold me'}) =>
    createZine(CreateZineOptions(format: format, pageCount: 8, paper: Paper.a4, name: name));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch: skip the welcome, the three samples are there', (t) async {
    final (s, dir, _) = await _services(seeded: false);
    await t.pumpWidget(_app(s));
    await _waitFor(t, find.text('Skip'));
    await t.tap(find.text('Skip'));
    await _waitFor(t, find.text('Sample'));
    expect(find.text('Soft Geometry'), findsOneWidget, reason: 'the middle sample sits in the centre');
    expect((await s.repo.all()).map((z) => z.name), ['Night Walks', 'Soft Geometry', 'Field Notes']);
    await _end(t, s, dir);
  });

  testWidgets('make a mini-zine: photo, text, undo/redo, preview, save', (t) async {
    final (s, dir, saver) = await _services();
    final photo = await _photoBytes();
    pickPhotoBytes = () async => photo;
    addTearDown(resetPhotoPicker);

    await t.pumpWidget(_app(s));
    await _waitFor(t, find.text('Other ways to start'));
    await t.tap(find.text('Other ways to start'));
    await _settle(t);
    await t.tap(find.byKey(const Key('empty-pages')));
    await _settle(t);
    await t.enterText(find.byKey(const Key('new-title')), 'Sea days');
    await t.tap(find.byKey(const Key('create')));
    await _waitFor(t, find.byType(EditorScreen));
    await _settle(t);

    // Cover photo through the (stand-in) picker
    await t.tap(find.byKey(const Key('tool-add-photo')));
    await _waitFor(t, find.text('Replace'));
    await _settle(t);
    // Autosave lands after a quiet moment.
    var zine = (await s.repo.all()).single;
    for (var i = 0; i < 50 && zine.pages.first.photo == null; i++) {
      await t.pump(const Duration(milliseconds: 100));
      zine = (await s.repo.all()).single;
    }
    final imageId = zine.pages.first.photo!.imageId;
    final rec = await s.images.getImage(imageId);
    expect((rec!.w, rec.h), (3000, 2000));
    expect((rec.pw, rec.ph), (1600, 1067));

    // Caption on page 3, then undo and redo
    await t.tap(find.byKey(const Key('next-spread')));
    await _settle(t);
    await t.tap(find.byKey(const ValueKey('page-3')));
    await _settle(t);
    await t.enterText(find.byKey(const Key('field-caption')), 'Salt in the air');
    await _settle(t, const Duration(seconds: 2));
    await t.tap(find.byKey(const Key('undo')));
    await _settle(t, const Duration(seconds: 2));
    zine = await _saved(t, s, (z) => z.pages[2].caption.isEmpty);
    expect(zine.pages[2].caption, '');
    await t.tap(find.byKey(const Key('redo')));
    await _settle(t, const Duration(seconds: 2));
    zine = await _saved(t, s, (z) => z.pages[2].caption.isNotEmpty);
    expect(zine.pages[2].caption, 'Salt in the air');

    // Preview: opens where the editor was (pages 2 and 3), then turn a page
    await t.tap(find.byTooltip('Preview'));
    await _waitFor(t, find.byType(PreviewScreen));
    await _settle(t);
    expect(find.text('Pages 2 and 3 of 8', findRichText: true), findsOneWidget);
    await t.tapAt(t.getRect(find.byKey(const Key('book'))).centerRight - const Offset(30, 0));
    await _settle(t, const Duration(seconds: 2));
    expect(find.text('Pages 4 and 5 of 8', findRichText: true), findsOneWidget);
    await t.tap(find.byTooltip('Back'));
    await _settle(t);

    // Save the PDF
    await t.tap(find.byTooltip('Print or share'));
    await _waitFor(t, find.byKey(const Key('check-next')));
    await _settle(t);
    await t.tap(find.byKey(const Key('check-next')));
    await _waitFor(t, find.byType(ExportScreen));
    await _settle(t);
    await t.tap(find.byKey(const Key('way-file')));
    await _settle(t);
    await t.tap(find.byKey(const Key('export-pdf')));
    for (var i = 0; i < 600 && saver.saved.isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(saver.saved, hasLength(1));
    final (name, bytes) = saver.saved.single;
    expect(name, endsWith('.pdf'));
    final pdf = PdfFile.parse(bytes);
    expect(pdf.pages, hasLength(1), reason: 'a mini-zine prints on one side of one sheet');
    expect(pdf.pages.single.placements, hasLength(8));
    final jpegs = pdf.pages.single.images.values.where((i) => i.filter == '/DCTDecode');
    expect(jpegs, hasLength(1), reason: 'only the cover has a photo');

    // The same zine, reloaded from storage, exports the same pages.
    final again = await s.pdfBuilder().build((await s.repo.get(zine.id))!);
    final pdf2 = PdfFile.parse(again.bytes);
    expect([for (final p in pdf2.pages.single.placements) (p.x, p.y, p.w, p.h)],
        [for (final p in pdf.pages.single.placements) (p.x, p.y, p.w, p.h)]);

    await _end(t, s, dir);
  });

  testWidgets('the phone makes a flip video in every shape', (t) async {
    final (s, dir, _) = await _services();
    for (final shape in VideoShape.values) {
      final bytes = await makeFlipVideo(
        createTestMini(),
        shape: shape,
        speed: VideoSpeed.quick,
        previews: s.previews,
        encoder: s.video,
        isCancelled: () => false,
        onProgress: (_, _) {},
      );
      expect(String.fromCharCodes(bytes!.sublist(4, 8)), 'ftyp');
      // To look at afterwards, like the export check's PDF.
      final out = await const MethodChannel('zinemaker/jpeg').invokeMethod<String>('externalFilesDir');
      await File('$out/flip-${shape.name}.mp4').writeAsBytes(bytes);
    }
    await _end(t, s, dir);
  }, timeout: const Timeout(Duration(minutes: 20)));

  testWidgets('mini-zine fold tutorial opens in the WebView', (t) async {
    final (s, dir, _) = await _services();
    await s.repo.put(createTestMini());
    await t.pumpWidget(_app(s));
    await _waitFor(t, find.text('Fold me'));
    await t.tap(find.byTooltip('More'));
    await _settle(t);
    TutorialView.messages.value = const [];
    await t.tap(find.text('How to fold'));
    await _startFolding(t);
    await _waitFor(t, find.byType(TutorialView));
    // The web bundle reports 'ready' once its 3D view is up.
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (!TutorialView.messages.value.contains('ready') && DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 250));
    }
    expect(TutorialView.messages.value, contains('ready'));
    expect(TutorialView.messages.value, isNot(contains('fallback')));
    expect(find.byType(TutorialView), findsOneWidget, reason: 'no fallback to pictures on a WebGL device');
    await _end(t, s, dir);
  });

  testWidgets('booklets get the picture steps', (t) async {
    final (s, dir, _) = await _services();
    await s.repo.put(createTestMini(format: ZineFormat.booklet, name: 'Booklet'));
    await t.pumpWidget(_app(s));
    await _waitFor(t, find.text('Booklet'));
    await t.tap(find.byTooltip('More'));
    await _settle(t);
    await t.tap(find.text('How to fold'));
    await _startFolding(t);
    expect(find.text('How to fold a booklet'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byKey(const Key('fold-next')));
      await _settle(t);
    }
    expect(find.text('Staple the fold'), findsOneWidget);
    await _end(t, s, dir);
  });
}
