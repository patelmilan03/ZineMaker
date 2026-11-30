// JPEG encoder benchmark (D3a). Not part of the app: run it on a real phone
// in profile mode with `-t lib/bench/jpeg_bench_main.dart` (see
// docs/m4-jpeg-benchmark.md).
//
// Every encoder gets the same 20 pages of an A3 stapled booklet (A4-size
// pages) drawn at 300 DPI through dart:ui, as the print path will. Each page
// is a photo page: a synthetic photograph with fine grain (so it compresses
// like a real photo, not like a flat test card), a caption block and a frame.
import 'dart:async';
import 'dart:io' show ProcessInfo;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../domain/core/config.dart';
import '../domain/core/imposition.dart' as imp;
import '../platform/jpeg/jpeg_encoder.dart';

const benchPageCount = 20;

int mmToPx(double mm, int dpi) => (mm / 25.4 * dpi).round();

class PageResult {
  PageResult({
    required this.page,
    required this.renderMs,
    required this.wallMs,
    required this.encoderMs,
    required this.bytes,
    required this.psnrDb,
  });

  final int page;
  final double renderMs; // dart:ui draw + rasterise + read back RGBA (same for every encoder)
  final double wallMs; // encode() call to JPEG bytes in Dart, including pixel copies
  final double encoderMs; // time inside the encoder only
  final int bytes;
  final double psnrDb; // decoded JPEG vs source pixels, RGB

  Map<String, Object?> toJson() => {
        'page': page,
        'renderMs': _r(renderMs),
        'wallMs': _r(wallMs),
        'encoderMs': _r(encoderMs),
        'bytes': bytes,
        'psnrDb': _r(psnrDb, 2),
      };
}

class EncoderRun {
  EncoderRun({
    required this.encoder,
    required this.widthPx,
    required this.heightPx,
    required this.quality,
    required this.pages,
    required this.totalEncodeMs,
    required this.totalRunMs,
    required this.rssBeforeMb,
    required this.peakRssMb,
    required this.runIndexSinceLaunch,
  });

  final String encoder;
  final int widthPx;
  final int heightPx;
  final int quality;
  final List<PageResult> pages;
  final double totalEncodeMs; // sum of per-page wall times
  final double totalRunMs; // whole loop incl. render and quality checks
  final double rssBeforeMb;
  final double peakRssMb; // sampled every 20 ms while encoding
  final int runIndexSinceLaunch; // 0 = first run after launch (cleanest memory reading)

  List<double> get _wall => pages.map((p) => p.wallMs).toList()..sort();
  double get medianWallMs => _median(_wall);
  double get maxWallMs => _wall.last;
  double get meanBytes => pages.map((p) => p.bytes).reduce((a, b) => a + b) / pages.length;
  int get totalBytes => pages.map((p) => p.bytes).reduce((a, b) => a + b);
  double get minPsnr => pages.map((p) => p.psnrDb).reduce(math.min);
  double get meanPsnr => pages.map((p) => p.psnrDb).reduce((a, b) => a + b) / pages.length;

  Map<String, Object?> toJson() => {
        'encoder': encoder,
        'page': '${widthPx}x$heightPx',
        'quality': quality,
        'runIndexSinceLaunch': runIndexSinceLaunch,
        'totalEncodeMs': _r(totalEncodeMs),
        'medianPageMs': _r(medianWallMs),
        'maxPageMs': _r(maxWallMs),
        'totalRunMs': _r(totalRunMs),
        'rssBeforeMb': _r(rssBeforeMb),
        'peakRssMb': _r(peakRssMb),
        'peakOverBaselineMb': _r(peakRssMb - rssBeforeMb),
        'totalBytes': totalBytes,
        'meanPageKb': _r(meanBytes / 1024),
        'meanPsnrDb': _r(meanPsnr, 2),
        'minPsnrDb': _r(minPsnr, 2),
        'pages': pages.map((p) => p.toJson()).toList(),
      };
}

double _r(double v, [int places = 1]) {
  final f = math.pow(10, places);
  return (v * f).round() / f;
}

double _median(List<double> sorted) {
  final n = sorted.length;
  return n.isOdd ? sorted[n ~/ 2] : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
}

double _rssMb() => ProcessInfo.currentRss / (1024 * 1024);

/// Source photographs, made once and shared by every encoder run.
class BenchSources {
  BenchSources._(this.photos, this.widthPx, this.heightPx);

  final List<ui.Image> photos;
  final int widthPx;
  final int heightPx;

  static Future<BenchSources> create() async {
    final page = imp.pageSize(ZineFormat.booklet, Paper.a3);
    final w = mmToPx(page.widthMm, printSettings.dpi);
    final h = mmToPx(page.heightMm, printSettings.dpi);
    // Photos slightly larger than the page, so each page can take a different crop.
    final pw = (w * 1.15).round();
    final ph = (h * 1.15).round();
    final photos = <ui.Image>[];
    for (final seed in [11, 29]) {
      final pixels = await Isolate.run(() => synthPhoto(pw, ph, seed));
      photos.add(await _imageFromPixels(pixels, pw, ph));
    }
    return BenchSources._(photos, w, h);
  }

  void dispose() {
    for (final p in photos) {
      p.dispose();
    }
  }
}

Future<ui.Image> _imageFromPixels(Uint8List rgba, int w, int h) {
  final c = Completer<ui.Image>();
  ui.decodeImageFromPixels(rgba, w, h, ui.PixelFormat.rgba8888, c.complete);
  return c.future;
}

/// Photo-like pixels: soft colour fields (three octaves of value noise),
/// a few hard-edged shapes, and per-pixel sensor grain. Deterministic per seed.
Uint8List synthPhoto(int w, int h, int seed) {
  final rnd = math.Random(seed);
  final out = Uint8List(w * h * 4);

  // Lattices for low-frequency colour (per channel) and mid-frequency luminance.
  List<Float32List> lattice(int cell, int channels) {
    final gw = w ~/ cell + 2, gh = h ~/ cell + 2;
    return List.generate(channels, (_) => Float32List.fromList(List.generate(gw * gh, (_) => rnd.nextDouble())));
  }

  const cells = [520, 140, 36];
  final colour = lattice(cells[0], 3);
  final mid = lattice(cells[1], 1)[0];
  final fine = lattice(cells[2], 1)[0];

  double sample(Float32List g, int cell, int x, int y) {
    final gw = w ~/ cell + 2;
    final fx = x / cell, fy = y / cell;
    final x0 = fx.floor(), y0 = fy.floor();
    final tx = fx - x0, ty = fy - y0;
    final sx = tx * tx * (3 - 2 * tx), sy = ty * ty * (3 - 2 * ty);
    final a = g[y0 * gw + x0], b = g[y0 * gw + x0 + 1];
    final c = g[(y0 + 1) * gw + x0], d = g[(y0 + 1) * gw + x0 + 1];
    return (a + (b - a) * sx) + ((c + (d - c) * sx) - (a + (b - a) * sx)) * sy;
  }

  // Hard-edged discs (like objects against a background).
  final discs = List.generate(9, (_) => [rnd.nextDouble() * w, rnd.nextDouble() * h, 60 + rnd.nextDouble() * 380, rnd.nextDouble() * 255]);

  var state = seed * 2654435761 & 0xffffffff;
  int grain() {
    // xorshift32, centred noise in about ±10 levels.
    state ^= (state << 13) & 0xffffffff;
    state ^= state >> 17;
    state ^= (state << 5) & 0xffffffff;
    return (state & 0x1f) - 16 + ((state >> 8) & 0x07) - 3;
  }

  var i = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final lum = 0.55 * sample(mid, cells[1], x, y) + 0.45 * sample(fine, cells[2], x, y);
      var r = 255 * (0.25 + 0.5 * sample(colour[0], cells[0], x, y)) * (0.55 + 0.6 * lum);
      var g = 255 * (0.25 + 0.5 * sample(colour[1], cells[0], x, y)) * (0.55 + 0.6 * lum);
      var b = 255 * (0.25 + 0.5 * sample(colour[2], cells[0], x, y)) * (0.55 + 0.6 * lum);
      for (final d in discs) {
        final dx = x - d[0], dy = y - d[1];
        if (dx * dx + dy * dy < d[2] * d[2]) {
          r = (r + d[3]) / 2;
          g = (g + 255 - d[3]) / 2;
          b = (b + d[3] / 2) / 2;
        }
      }
      final n = grain();
      out[i++] = (r + n).round().clamp(0, 255);
      out[i++] = (g + n).round().clamp(0, 255);
      out[i++] = (b + n).round().clamp(0, 255);
      out[i++] = 255;
    }
  }
  return out;
}

/// Draws page [index] (0-based) at full print size and reads back RGBA.
Future<Uint8List> renderPage(BenchSources src, int index) async {
  final w = src.widthPx, h = src.heightPx;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  final photo = src.photos[index % src.photos.length];

  canvas.drawRect(ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..color = const ui.Color(0xFFFFFFFF));
  // A different crop (and mirror on odd pages) for every page.
  final ox = (photo.width - w) * ((index * 7) % 10) / 9;
  final oy = (photo.height - h) * ((index * 3) % 10) / 9;
  canvas.save();
  if (index.isOdd) {
    canvas.translate(w.toDouble(), 0);
    canvas.scale(-1, 1);
  }
  canvas.drawImageRect(
    photo,
    ui.Rect.fromLTWH(ox, oy, w.toDouble(), h.toDouble() * 0.82),
    ui.Rect.fromLTWH(0, 0, w.toDouble(), h * 0.82),
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
  canvas.restore();

  // Caption block under the photo, like a photo page with text.
  final tp = TextPainter(
    text: TextSpan(
      text: 'PAGE ${index + 1}  ·  the quick brown fox jumps over the lazy dog. '
          'Zines are small, cheap and folded by hand.',
      style: const TextStyle(fontFamily: 'monospace', fontSize: 64, color: ui.Color(0xFF111111)),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout(maxWidth: w * 0.86);
  tp.paint(canvas, ui.Offset(w * 0.07, h * 0.85));
  tp.dispose();
  canvas.drawRect(
    ui.Rect.fromLTWH(24, 24, w - 48.0, h - 48.0),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 6
      ..color = const ui.Color(0xFF111111),
  );

  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  return data!.buffer.asUint8List();
}

/// Peak signal-to-noise ratio over RGB between [a] and [b] (same size, RGBA).
double psnr(Uint8List a, Uint8List b) {
  assert(a.length == b.length);
  var sum = 0.0;
  for (var i = 0; i < a.length; i += 4) {
    final dr = a[i] - b[i], dg = a[i + 1] - b[i + 1], db = a[i + 2] - b[i + 2];
    sum += dr * dr + dg * dg + db * db;
  }
  final mse = sum / (a.length / 4 * 3);
  return mse == 0 ? 99 : 10 * math.log(255 * 255 / mse) / math.ln10;
}

/// Decodes a JPEG with the platform decoder (the same for every encoder).
Future<Uint8List> decodeJpeg(Uint8List jpeg) async {
  final codec = await ui.instantiateImageCodec(jpeg);
  final frame = await codec.getNextFrame();
  codec.dispose();
  final data = await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
  frame.image.dispose();
  return data!.buffer.asUint8List();
}

int _runsSinceLaunch = 0;

/// Runs one encoder over all pages. [onProgress] gets (pagesDone, total).
Future<EncoderRun> runEncoder(
  BenchSources src,
  JpegEncoder encoder, {
  void Function(int done, int total)? onProgress,
}) async {
  final quality = (printSettings.jpegQuality * 100).round();
  final runIndex = _runsSinceLaunch++;
  final pages = <PageResult>[];
  final rssBefore = _rssMb();
  var peak = rssBefore;
  final sampler = Timer.periodic(const Duration(milliseconds: 20), (_) => peak = math.max(peak, _rssMb()));
  final runWatch = Stopwatch()..start();
  var totalEncodeUs = 0;
  try {
    for (var i = 0; i < benchPageCount; i++) {
      final rw = Stopwatch()..start();
      final rgba = await renderPage(src, i);
      final renderUs = rw.elapsedMicroseconds;

      final ew = Stopwatch()..start();
      final result = await encoder.encode(rgba, src.widthPx, src.heightPx, quality: quality);
      final wallUs = ew.elapsedMicroseconds;
      totalEncodeUs += wallUs;
      peak = math.max(peak, _rssMb());

      final decoded = await decodeJpeg(result.bytes);
      pages.add(PageResult(
        page: i + 1,
        renderMs: renderUs / 1000,
        wallMs: wallUs / 1000,
        encoderMs: result.encodeMicros / 1000,
        bytes: result.bytes.length,
        psnrDb: psnr(rgba, decoded),
      ));
      onProgress?.call(i + 1, benchPageCount);
    }
  } finally {
    sampler.cancel();
  }
  return EncoderRun(
    encoder: encoder.name,
    widthPx: src.widthPx,
    heightPx: src.heightPx,
    quality: quality,
    pages: pages,
    totalEncodeMs: totalEncodeUs / 1000,
    totalRunMs: runWatch.elapsedMicroseconds / 1000,
    rssBeforeMb: rssBefore,
    peakRssMb: peak,
    runIndexSinceLaunch: runIndex,
  );
}
