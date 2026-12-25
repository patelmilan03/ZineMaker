// The flip video: when pages turn, what a frame holds, and the screen that
// makes, saves and shares it.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/pdf_saver.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/platform/images/preview_cache.dart';
import 'package:zinemaker/ui/core/theme.dart';
import 'package:zinemaker/ui/export/flip_video.dart';
import 'package:zinemaker/ui/export/widgets/export_screen.dart';
import 'package:zinemaker/ui/export/widgets/video_screen.dart';

import 'support/test_app.dart';

Zine _zine({int pages = 8}) =>
    createZine(CreateZineOptions(format: pages == 8 ? ZineFormat.mini : ZineFormat.booklet, pageCount: pages, paper: Paper.a4, name: 'Flip Me'));

Future<void> _settle(WidgetTester t, [int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 80));
  }
}

Future<void> _until(WidgetTester t, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await _settle(t, 6);
  }
  expect(done(), isTrue);
}

void main() {
  group('timeline', () {
    test('starts on the cover, ends on the back, never turns back', () {
      for (final speed in VideoSpeed.values) {
        for (final leaves in [2, 4, 10]) {
          final line = FlipTimeline(leaves, speed);
          expect(line.turnedAt(0), 0);
          expect(line.turnedAt(0.8), 0);
          expect(line.turnedAt(line.seconds), leaves);
          var last = 0.0;
          for (final p in line.pictures) {
            expect(p.turned, greaterThanOrEqualTo(last));
            last = p.turned;
          }
          expect(last, leaves);
        }
      }
    });

    test('a still page is drawn once and held; the frames add up to the length', () {
      const line = FlipTimeline(4, VideoSpeed.normal);
      final pictures = line.pictures;
      expect(line.seconds, closeTo(7.3, 0.001));
      expect(pictures.fold(0, (n, p) => n + p.frames), (line.seconds * FlipTimeline.fps).round());
      for (final rest in [0.0, 1.0, 2.0, 3.0, 4.0]) {
        expect(pictures.where((p) => p.turned == rest).single.frames, greaterThan(10));
      }
      expect(pictures.length, lessThan(line.seconds * FlipTimeline.fps * 0.6));
    });
  });

  testWidgets('a film is 1080p, or 720p where that is all the phone can do', (t) async {
    final previews = PreviewCache((_) async => null);
    addTearDown(previews.dispose);
    Future<Object?> make(FakeVideo video, VideoShape shape, {bool cancel = false}) => t.runAsync<Object?>(() async {
          try {
            return await makeFlipVideo(
              _zine(pages: 4),
              shape: shape,
              speed: VideoSpeed.quick,
              previews: previews,
              encoder: video,
              isCancelled: () => cancel && video.pictures > 3,
              onProgress: (_, _) {},
            );
          } catch (e) {
            return e;
          }
        });

    final big = FakeVideo();
    expect(await make(big, VideoShape.story), isNotNull);
    expect(big.size, (width: 1080, height: 1920, fps: 30));
    expect(big.frames, (const FlipTimeline(2, VideoSpeed.quick).seconds * 30).round());
    expect((big.finished, big.cancelled), (true, false));
    // Between two grid lines the first corner is bare mat.
    int at(int x, int y, int c) => big.first![(y * 1080 + x) * 4 + c];
    final mat = Zm.mat;
    expect([for (var c = 0; c < 3; c++) at(60, 60, c)], [for (final v in [mat.r, mat.g, mat.b]) (v * 255).round()]);
    // The cover lies in the middle, a little above it.
    expect([for (var c = 0; c < 3; c++) at(540, 900, c)], isNot([for (var c = 0; c < 3; c++) at(60, 60, c)]));

    final small = FakeVideo()..largest = 1280;
    await make(small, VideoShape.wide);
    expect(small.size, (width: 1280, height: 720, fps: 30));

    expect(await make(FakeVideo()..largest = 100, VideoShape.post), isA<NoVideoEncoder>());

    final stopped = FakeVideo();
    expect(await make(stopped, VideoShape.post, cancel: true), isNull);
    expect((stopped.pictures, stopped.finished, stopped.cancelled), (4, false, true));
  });

  group('screen', () {
    late TestEnv env;
    setUp(() async => env = await TestEnv.create());
    tearDown(() => env.dispose());

    Future<void> open(WidgetTester t, {bool still = false}) async {
      await t.runAsync(() => env.repo.put(_zine()));
      t.view.physicalSize = const Size(1080, 2340);
      t.view.devicePixelRatio = 1.8;
      if (still) t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await t.pumpWidget(env.app());
      await _settle(t);
      await t.tap(find.byTooltip('Print or share'));
      await _settle(t);
      await t.tap(find.byKey(const Key('check-next')));
      await _settle(t);
      expect(find.byType(ExportScreen), findsOneWidget);
      final way = find.byKey(const Key('way-video'));
      await t.ensureVisible(way);
      await t.tap(way);
      await _settle(t);
      await t.tap(find.byKey(const Key('export-video')));
      await _settle(t);
      expect(find.byType(VideoScreen), findsOneWidget);
    }

    testWidgets('saves to the gallery, shares the same file, makes a new one for a new shape', (t) async {
      await open(t);
      expect(find.text('7 seconds, no sound'), findsOneWidget);
      await t.tap(find.text('Quick'));
      await _settle(t, 3);
      expect(find.text('6 seconds, no sound'), findsOneWidget);
      await t.tap(find.text('Post'));
      await _settle(t, 3);
      await t.tap(find.byKey(const Key('video-save')));
      await t.pump();
      expect(find.text('Turning the pages'), findsOneWidget);
      await _until(t, () => env.saver.gallery.isNotEmpty);
      await _settle(t);
      expect(env.saver.gallery.single.single.name, 'flip-me-post.mp4');
      expect(env.video.size, (width: 1080, height: 1080, fps: 30));
      expect(find.text('The video is in your gallery.'), findsOneWidget);

      final made = env.video.first;
      env.video.first = null;
      await t.tap(find.byKey(const Key('video-share')));
      await _settle(t);
      expect(env.saver.shared.single.single.name, 'flip-me-post.mp4');
      expect(made, isNotNull);
      expect(env.video.first, isNull); // not made twice

      await t.tap(find.text('Wide'));
      await _settle(t, 3);
      await t.tap(find.byKey(const Key('video-share')));
      await _until(t, () => env.saver.shared.length == 2);
      expect(env.video.size, (width: 1920, height: 1080, fps: 30));
    });

    testWidgets('can be cancelled, by the button or by going back', (t) async {
      await open(t, still: true);
      for (final stop in [
        () => t.tap(find.text('Cancel')),
        () async => t.state<NavigatorState>(find.byType(Navigator).first).maybePop(),
      ]) {
        await t.tap(find.byKey(const Key('video-save')));
        await t.pump();
        await stop();
        await _until(t, () => find.byKey(const Key('video-save')).evaluate().isNotEmpty);
        expect(env.video.cancelled, isTrue);
        expect(find.text('Stopped. No video was made.'), findsOneWidget);
        env.video.cancelled = false;
      }
      expect(env.saver.gallery, isEmpty);
    });

    testWidgets('a video is handed over as an MP4', (t) async {
      final calls = <Object?>[];
      const channel = MethodChannel('zinemaker/files');
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (c) async {
        calls.add((c.method, ((c.arguments as Map)['files'] as List).cast<Map>().single['mime']));
        return true;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      await const AndroidPdfSaver().saveToGallery([(name: 'a-story.mp4', bytes: Uint8List(1))]);
      expect(calls, [('saveToGallery', 'video/mp4')]);
    });
  });
}
