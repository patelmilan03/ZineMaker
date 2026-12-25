// Photo looks (#230): black and white, halftone, two-ink riso and film grain.
// Dart port of web/src/core/looks.ts; shared/fixtures/looks.json checks that
// both give the same picture byte for byte.

import 'dart:math' as math;
import 'dart:typed_data';

enum PhotoLook {
  bw('bw', 'Black and white'),
  halftone('halftone', 'Halftone'),
  riso('riso', 'Riso'),
  grain('grain', 'Film grain');

  const PhotoLook(this.key, this.label);
  final String key;
  final String label;

  /// Drawn with dots, so the dot size matters.
  bool get usesDots => this == halftone || this == riso;

  static PhotoLook? parse(String? key) => values.where((v) => v.key == key).firstOrNull;
}

const defaultDot = 0.35;

/// Riso ink pairs: the light ink, then the dark one.
const inkPairs = [
  (name: 'Pink and blue', light: '#ff6096', dark: '#1c3c96'),
  (name: 'Yellow and green', light: '#f7be28', dark: '#0b4a3e'),
  (name: 'Orange and navy', light: '#ff8a3d', dark: '#1b1464'),
  (name: 'Teal and berry', light: '#3fb8a8', dark: '#b3134f'),
];

/// Dots and grain need pixels to be drawn with: smaller photos are enlarged to this long edge first.
const lookMinEdge = 1600;

/// Grains along the photo's long edge.
const _grains = 1000;

/// Uncoated paper, seen between the dots.
const _stock = [251, 250, 246];
const _toner = [18, 22, 20];

/// The part of a photo that sets its look.
class LookSettings {
  const LookSettings({this.look, this.dot, this.inks});

  factory LookSettings.fromJson(Map<String, dynamic> json) =>
      LookSettings(look: PhotoLook.parse(json['look'] as String?), dot: (json['dot'] as num?)?.toDouble(), inks: (json['inks'] as num?)?.toInt());

  /// Reads [key] back.
  factory LookSettings.fromKey(String key) {
    final p = key.split(':');
    return LookSettings(look: PhotoLook.parse(p[0]), dot: p.length > 1 ? double.parse(p[1]) : null, inks: p.length > 2 ? int.parse(p[2]) : null);
  }

  final PhotoLook? look; // null = as it was taken
  final double? dot; // dot size of halftone and riso, 0..1; null = defaultDot
  final int? inks; // which of inkPairs riso prints with; null = 0

  double get dotOrDefault => dot ?? defaultDot;
  int get inksOrDefault => inks ?? 0;

  LookSettings withDot(double dot) => LookSettings(look: look, dot: dot, inks: inks);
  LookSettings withInks(int inks) => LookSettings(look: look, dot: dot, inks: inks);

  /// The same settings with another look; dots and inks are kept for a change of mind.
  LookSettings withLook(PhotoLook? look) => LookSettings(look: look, dot: dot, inks: inks);

  Map<String, Object?> toJson() => {
        if (look != null) 'look': look!.key,
        if (dot != null) 'dot': dot,
        if (inks != null) 'inks': inks,
      };

  /// The same for two photos exactly when their finished pictures are the same.
  String get key {
    final l = look;
    if (l == null) return '';
    final d = dotOrDefault;
    return [
      l.key,
      if (l.usesDots) d == d.truncateToDouble() ? '${d.toInt()}' : '$d',
      if (l == PhotoLook.riso) '$inksOrDefault',
    ].join(':');
  }
}

double _clamp(double v, double lo, double hi) => math.min(hi, math.max(lo, v));
int _byte(double v) => (_clamp(v, 0, 255) + 0.5).floor();
List<int> _rgb(String hex) => [for (var i = 1; i < 7; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];

/// Pixel size to work at for a picture of this size.
({int w, int h}) lookSize(PhotoLook look, int w, int h) {
  final edge = math.max(w, h);
  if (look == PhotoLook.bw || edge >= lookMinEdge) return (w: w, h: h);
  final s = lookMinEdge / edge;
  return (w: math.max(1, (w * s + 0.5).floor()), h: math.max(1, (h * s + 0.5).floor()));
}

/// Even noise in -0.5..0.5 for one grain.
double _noise(int x, int y) {
  var h = (x * 374761393 + y * 668265263) & 0xffffffff;
  h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff;
  return ((h ^ (h >> 16)) & 255) / 255 - 0.5;
}

/// Ink cover (0..1) at a pixel for one screen of round dots.
double _screen(int x, int y, double cos, double sin, double soft, double light) {
  final u = x * cos + y * sin;
  final v = y * cos - x * sin;
  final du = u - (u + 0.5).floorToDouble();
  final dv = v - (v + 0.5).floorToDouble();
  final r = math.sqrt((1 - math.min(255, light) / 255) / math.pi) * 1.08;
  return _clamp((r - math.sqrt(du * du + dv * dv)) * soft + 0.5, 0, 1);
}

/// Changes [px] (RGBA, [w] x [h]) in place.
void applyLook(Uint8List px, int w, int h, LookSettings s) {
  final look = s.look;
  if (look == null) return;
  final n = w * h * 4;
  double grey(int i) => 0.299 * px[i] + 0.587 * px[i + 1] + 0.114 * px[i + 2];
  // Stretch the tones first: the darkest and lightest 1% become black and white.
  final hist = Uint32List(256);
  for (var i = 0; i < n; i += 4) {
    hist[grey(i).floor()]++;
  }
  final few = w * h * 0.01;
  var lo = 0, hi = 255;
  for (var sum = hist[0]; lo < 120 && sum < few; sum += hist[lo]) {
    lo++;
  }
  for (var sum = hist[255]; hi > 135 && sum < few; sum += hist[hi]) {
    hi--;
  }
  final stretch = 255 / (hi - lo);

  if (look == PhotoLook.bw) {
    for (var i = 0; i < n; i += 4) {
      px[i] = px[i + 1] = px[i + 2] = _byte((grey(i) - lo) * stretch);
    }
    return;
  }
  if (look == PhotoLook.grain) {
    final per = _grains / math.max(w, h);
    for (var y = 0, i = 0; y < h; y++) {
      final gy = (y * per).floor();
      for (var x = 0; x < w; x++, i += 4) {
        final e = _noise((x * per).floor(), gy) * 62;
        px[i] = _byte((px[i] - lo) * stretch * 0.98 + 16 + e);
        px[i + 1] = _byte((px[i + 1] - lo) * stretch * 0.92 + 16 + e);
        px[i + 2] = _byte((px[i + 2] - lo) * stretch * 0.8 + 18 + e);
      }
    }
    return;
  }
  final cell = math.max(3.0, w * (0.006 + 0.018 * _clamp(s.dotOrDefault, 0, 1)));
  final soft = cell * 0.9;
  (double, double) turn(int deg) => (math.cos((deg * math.pi) / 180) / cell, math.sin((deg * math.pi) / 180) / cell);
  if (look == PhotoLook.halftone) {
    final (cos, sin) = turn(45);
    for (var y = 0, i = 0; y < h; y++) {
      for (var x = 0; x < w; x++, i += 4) {
        final m = _screen(x, y, cos, sin, soft, _clamp((grey(i) - lo) * stretch, 0, 255));
        for (var q = 0; q < 3; q++) {
          px[i + q] = _byte(_stock[q] + (_toner[q] - _stock[q]) * m);
        }
      }
    }
    return;
  }
  final pair = inkPairs.elementAtOrNull(s.inksOrDefault) ?? inkPairs.first;
  final light = _rgb(pair.light), dark = _rgb(pair.dark);
  final (cos1, sin1) = turn(15);
  final (cos2, sin2) = turn(75);
  for (var y = 0, i = 0; y < h; y++) {
    for (var x = 0; x < w; x++, i += 4) {
      final g = _clamp((grey(i) - lo) * stretch, 0, 255);
      final a = _screen(x, y, cos1, sin1, soft, g * 1.15);
      final b = _screen(x, y, cos2, sin2, soft, g * 1.7);
      // Two see-through inks on top of each other.
      for (var q = 0; q < 3; q++) {
        px[i + q] = _byte(_stock[q] * (1 - a + (a * light[q]) / 255) * (1 - b + (b * dark[q]) / 255));
      }
    }
  }
}
