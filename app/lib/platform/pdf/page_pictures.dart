// Single pages as pictures for sharing: the page alone, or lying on the
// cutting mat or white paper in a square or story shape.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/core/items.dart';
import '../../domain/core/layout.dart';
import '../../domain/core/model.dart';
import '../images/images.dart';
import '../jpeg/jpeg_encoder.dart';
import '../render/render.dart';

enum PictureShape {
  page('As the page'),
  square('Square'),
  story('Story');

  const PictureShape(this.label);
  final String label;
}

/// What lies around the page. The mat is drawn in the look's own colours.
sealed class PictureGround {
  const PictureGround();
}

class MatGround extends PictureGround {
  const MatGround({required this.mat, required this.line, required this.shadow});
  final ui.Color mat, line, shadow;
}

class WhiteGround extends PictureGround {
  const WhiteGround();
}

/// The page as large as it fits, white where it doesn't reach.
class NoGround extends PictureGround {
  const NoGround();
}

const _width = 1080.0;

/// One page as a JPEG, 1080 px wide.
Future<Uint8List> pagePicture(
  Zine zine,
  int page, {
  required PictureShape shape,
  required PictureGround ground,
  required PrintImages images,
  required JpegEncoder encoder,
}) async {
  final size = zinePageSize(zine);
  final aspect = size.widthMm / size.heightMm;
  final h = switch (shape) {
    PictureShape.page => (_width / aspect).roundToDouble(),
    PictureShape.square => _width,
    PictureShape.story => 1920.0,
  };
  final bare = shape == PictureShape.page || ground is NoGround;
  final share = bare ? 1.0 : 0.84;
  final ph = math.min(h * share, _width * share / aspect);
  final pw = ph * aspect;
  final k = pw / size.widthMm;

  final sources = <String, ImageSource>{};
  Future<void> load(Photo? photo, Box slot) async {
    if (photo == null) return;
    // Decoded larger than the slot, so zooming in stays sharp.
    final src = await images.loadPhoto(photo, slot.w * k * photo.zoom, slot.h * k * photo.zoom);
    if (src == null) return;
    sources[photo.pictureKey]?.img.dispose();
    sources[photo.pictureKey] = src;
  }

  final content = zine.pages[page - 1];
  // A photo across two pages is wider than the page.
  await load(content.photo, boxesOf(zine, page).photo ?? Box(x: 0, y: 0, w: size.widthMm, h: size.heightMm));
  for (final it in content.items) {
    if (!it.parked) await load(it.photo, itemBox(it, size.widthMm, size.heightMm));
  }

  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec);
  final whole = ui.Rect.fromLTWH(0, 0, _width, h);
  canvas.drawRect(whole, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  final at = ui.Rect.fromLTWH((_width - pw) / 2, (h - ph) / 2, pw, ph);
  if (!bare && ground is MatGround) {
    canvas.drawRect(whole, ui.Paint()..color = ground.mat);
    final line = ui.Paint()..color = ground.line;
    for (var i = 45.0; i < math.max(_width, h); i += 90) {
      canvas
        ..drawRect(ui.Rect.fromLTWH(i, 0, 2, h), line)
        ..drawRect(ui.Rect.fromLTWH(0, i, _width, 2), line);
    }
    canvas.drawRect(
      at.shift(const ui.Offset(16, 24)),
      ui.Paint()
        ..color = ground.shadow
        ..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 25),
    );
  }
  canvas
    ..save()
    ..translate(at.left, at.top)
    ..clipRect(ui.Offset.zero & at.size);
  drawPage(canvas, zine, page, k: k, target: RenderTarget.print, getImage: (id) => sources[id]);
  canvas.restore();
  final picture = rec.endRecording();
  final image = await picture.toImage(_width.round(), h.round());
  picture.dispose();
  for (final s in sources.values) {
    s.img.dispose();
  }
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return (await encoder.encode(data!.buffer.asUint8List(), _width.round(), h.round(), quality: 92)).bytes;
}
