// The flip video: the preview's book on the mat, its pages turning by
// themselves. The screen's preview and the MP4's frames are the same drawing.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../domain/core/model.dart';
import '../../platform/images/preview_cache.dart';
import '../../platform/video/video_encoder.dart';
import '../core/theme.dart';
import '../preview/widgets/page_flip.dart';
import '../preview/widgets/page_images.dart';

enum VideoShape {
  story('Story', Size(360, 640)),
  post('Post', Size(360, 360)),
  wide('Wide', Size(640, 360));

  const VideoShape(this.label, this.size);
  final String label;

  /// The size it is drawn at; the file has 3 pixels to each of these.
  final Size size;
}

enum VideoSpeed {
  slow('Slow', 1.9),
  normal('Normal', 1.35),
  quick('Quick', 0.9);

  const VideoSpeed(this.label, this.perLeaf);
  final String label;

  /// Seconds from one page turn to the next.
  final double perLeaf;
}

/// When which page turns: a look at the cover, every leaf in turn, and a look
/// at the back.
class FlipTimeline {
  const FlipTimeline(this.leaves, this.speed);

  final int leaves;
  final VideoSpeed speed;

  static const fps = 30;

  /// The first turn starts here, in seconds.
  static const _cover = 0.8;

  /// How much of a leaf's time it moves; the rest is for looking.
  static const _moving = 0.62;

  double get seconds => 1 + leaves * speed.perLeaf + 0.9;

  /// Leaves turned at [time]: 2.5 is the third leaf halfway.
  double turnedAt(double time) {
    final u = ((time - _cover) / speed.perLeaf).clamp(0.0, leaves.toDouble());
    if (u >= leaves) return leaves.toDouble();
    final p = math.min(1.0, (u - u.floor()) / _moving);
    return u.floor() + p * p * (3 - 2 * p);
  }

  /// The pictures to draw, and for how many frames each one stays.
  List<({double turned, int frames})> get pictures {
    final out = <({double turned, int frames})>[];
    for (var i = 0; i < (seconds * fps).round(); i++) {
      final turned = turnedAt(i / fps);
      if (out.isNotEmpty && out.last.turned == turned) {
        out.last = (turned: turned, frames: out.last.frames + 1);
      } else {
        out.add((turned: turned, frames: 1));
      }
    }
    return out;
  }
}

/// One frame. It scales to the size it is given, so the preview and the file
/// match.
class FlipFramePainter extends CustomPainter {
  FlipFramePainter({required this.zine, required this.shape, required this.turned, required this.images})
      : super(repaint: Listenable.merge([turned, images]));

  final Zine zine;
  final VideoShape shape;
  final Animation<double> turned;
  final PageImages images;

  static double _aspect(Zine zine) {
    final s = zinePageSize(zine);
    return s.widthMm / s.heightMm;
  }

  static double _openHeight(Zine zine, VideoShape shape) =>
      math.min(shape.size.height * 0.66, shape.size.width * 0.9 / (2 * _aspect(zine)));

  /// Width of a page of the open book, in the shape's own units.
  static double pageWidth(Zine zine, VideoShape shape) => _openHeight(zine, shape) * _aspect(zine);

  @override
  void paint(Canvas canvas, Size size) {
    final s = shape.size;
    final aspect = _aspect(zine);
    final closed = math.min(s.height * 0.62, s.width * 0.62 / aspect);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(size.width / s.width, size.height / s.height)
      ..drawRect(Offset.zero & s, Paint()..color = Zm.mat);
    MatPainter(Zm.onMat).paint(canvas, s);
    canvas
      ..save()
      ..translate(0, s.height * -0.03);
    PageFlipPainter(
      t: turned,
      images: images,
      leaves: zine.pageCount ~/ 2,
      pageWidth: pageWidth(zine, shape),
      aspect: aspect,
      closedScale: closed / _openHeight(zine, shape),
    ).paint(canvas, s);
    canvas.restore();
    final title = TextPainter(
      text: TextSpan(text: zine.name, style: zmBig.copyWith(fontSize: s.shortestSide * 0.062, letterSpacing: 0)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: s.width * 0.86);
    title.paint(canvas, Offset((s.width - title.width) / 2, s.height * 0.9 - title.height / 2));
    title.dispose();
    canvas.restore();
  }

  @override
  bool shouldRepaint(FlipFramePainter old) => old.zine != zine || old.shape != shape || old.turned != turned || old.images != images;
}

/// No encoder on this phone takes any of our sizes.
class NoVideoEncoder implements Exception {
  const NoVideoEncoder();
}

/// Makes the MP4. Null when [isCancelled] said so on the way.
Future<Uint8List?> makeFlipVideo(
  Zine zine, {
  required VideoShape shape,
  required VideoSpeed speed,
  required PreviewCache previews,
  required VideoEncoder encoder,
  required bool Function() isCancelled,
  required void Function(double done, int page) onProgress,
}) async {
  await previews.load(imageIdsOf(zine));
  // 1080p, or 720p where the phone can't do more.
  var scale = 3;
  Future<bool> start() => encoder.start(width: shape.size.width.round() * scale, height: shape.size.height.round() * scale, fps: FlipTimeline.fps);
  if (!await start()) {
    scale = 2;
    if (!await start()) throw const NoVideoEncoder();
  }
  final images = PageImages(previews);
  try {
    final pictures = FlipTimeline(zine.pageCount ~/ 2, speed).pictures;
    for (final (i, p) in pictures.indexed) {
      if (isCancelled()) return null;
      images.show(zine, p.turned.floor(), FlipFramePainter.pageWidth(zine, shape) * scale);
      onProgress(i / pictures.length, math.min(zine.pageCount, math.max(1, p.turned.round() * 2)));
      await encoder.frame(await _frame(zine, shape, p.turned, images, scale), repeat: p.frames);
    }
    if (isCancelled()) return null;
    return await encoder.finish();
  } finally {
    images.dispose();
    // Nothing is left to stop after finish(); anything else is thrown away.
    await encoder.cancel();
  }
}

Future<Uint8List> _frame(Zine zine, VideoShape shape, double turned, PageImages images, int scale) async {
  final size = shape.size * scale.toDouble();
  final recorder = ui.PictureRecorder();
  FlipFramePainter(zine: zine, shape: shape, turned: AlwaysStoppedAnimation(turned), images: images).paint(Canvas(recorder), size);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}
