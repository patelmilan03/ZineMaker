// Dart port of pixelmatch 8.0.0 (ISC, Mapbox), the comparison the web's M3
// goldens use (D14f), for opaque images only: OKLab HyAB colour distance with
// a threshold, and its anti-aliased pixel detection (Vysniauskas 2009), so
// Flutter and web sheets are judged by the same rule.
import 'dart:math' as math;
import 'dart:typed_data';

final _lin = () {
  final t = Float64List(256);
  for (var i = 0; i < 256; i++) {
    final c = i / 255;
    t[i] = c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  }
  return t;
}();

double _cbrt(double x) => x <= 0 ? 0 : math.pow(x, 1 / 3).toDouble();

const _toeK1 = 0.206, _toeK2 = 0.03, _toeK3 = (1 + _toeK1) / (1 + _toeK2);

double _lightness(double l, double m, double s) {
  final L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  final x = _toeK3 * L - _toeK1;
  return 0.5 * (x + math.sqrt(x * x + 4 * _toeK2 * _toeK3 * L));
}

/// Cube-rooted LMS and toe-corrected lightness per opaque RGB, cached.
final _cache = <int, Float64List>{};

Float64List _oklab(int r, int g, int b) {
  final key = (r << 16) | (g << 8) | b;
  return _cache.putIfAbsent(key, () {
    final lr = _lin[r], lg = _lin[g], lb = _lin[b];
    final l = _cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb);
    final m = _cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb);
    final s = _cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb);
    return Float64List.fromList([l, m, s, _lightness(l, m, s)]);
  });
}

bool _differs(Uint8List a, Uint8List b, int k, double maxDelta) {
  final p = _oklab(a[k], a[k + 1], a[k + 2]);
  final q = _oklab(b[k], b[k + 1], b[k + 2]);
  final dLr = p[3] - q[3];
  final rest = maxDelta - dLr.abs();
  if (rest >= 0) {
    final dl = p[0] - q[0], dm = p[1] - q[1], ds = p[2] - q[2];
    final da = 1.9779984951 * dl - 2.4285922050 * dm + 0.4505937099 * ds;
    final db = 0.0259040371 * dl + 0.7827717662 * dm - 0.8086757660 * ds;
    if (da * da + db * db <= rest * rest) return false;
  }
  return true;
}

double _brightnessDelta(Uint8List img, int m, int r1, int g1, int b1) {
  final dr = r1 - img[m], dg = g1 - img[m + 1], db = b1 - img[m + 2];
  if (dr == 0 && dg == 0 && db == 0) return 0;
  return dr * 0.29889531 + dg * 0.58662247 + db * 0.11448223;
}

bool _hasManySiblings(Uint32List img, int x1, int y1, int width, int height) {
  final x0 = math.max(x1 - 1, 0), y0 = math.max(y1 - 1, 0);
  final x2 = math.min(x1 + 1, width - 1), y2 = math.min(y1 + 1, height - 1);
  final val = img[y1 * width + x1];
  var zeroes = x1 == x0 || x1 == x2 || y1 == y0 || y1 == y2 ? 1 : 0;
  for (var x = x0; x <= x2; x++) {
    for (var y = y0; y <= y2; y++) {
      if (x == x1 && y == y1) continue;
      if (val == img[y * width + x]) zeroes++;
      if (zeroes > 2) return true;
    }
  }
  return false;
}

bool _antialiased(Uint8List img, int x1, int y1, int width, int height, Uint32List a32, Uint32List b32) {
  final x0 = math.max(x1 - 1, 0), y0 = math.max(y1 - 1, 0);
  final x2 = math.min(x1 + 1, width - 1), y2 = math.min(y1 + 1, height - 1);
  final pos = (y1 * width + x1) * 4;
  final cr = img[pos], cg = img[pos + 1], cb = img[pos + 2];
  var zeroes = x1 == x0 || x1 == x2 || y1 == y0 || y1 == y2 ? 1 : 0;
  var min = 0.0, max = 0.0;
  var minX = 0, minY = 0, maxX = 0, maxY = 0;
  for (var x = x0; x <= x2; x++) {
    for (var y = y0; y <= y2; y++) {
      if (x == x1 && y == y1) continue;
      final delta = _brightnessDelta(img, (y * width + x) * 4, cr, cg, cb);
      if (delta == 0) {
        zeroes++;
        if (zeroes > 2) return false;
      } else if (delta < min) {
        min = delta;
        minX = x;
        minY = y;
      } else if (delta > max) {
        max = delta;
        maxX = x;
        maxY = y;
      }
    }
  }
  if (min == 0 || max == 0) return false;
  return (_hasManySiblings(a32, minX, minY, width, height) && _hasManySiblings(b32, minX, minY, width, height)) ||
      (_hasManySiblings(a32, maxX, maxY, width, height) && _hasManySiblings(b32, maxX, maxY, width, height));
}

/// Number of differing pixels between two opaque RGBA images of the same
/// size. [ignore] skips pixels; [diff], if given, is filled red where pixels
/// differ, yellow where they differ only by anti-aliasing, faint grey elsewhere.
int pixelmatch(Uint8List img1, Uint8List img2, int width, int height,
    {double threshold = 0.1, bool Function(int x, int y)? ignore, Uint8List? diff}) {
  final a32 = Uint32List.view(img1.buffer, img1.offsetInBytes, width * height);
  final b32 = Uint32List.view(img2.buffer, img2.offsetInBytes, width * height);
  var count = 0;
  for (var i = 0, pos = 0; i < width * height; i++, pos += 4) {
    final x = i % width, y = i ~/ width;
    var differs = a32[i] != b32[i] && !(ignore?.call(x, y) ?? false) && _differs(img1, img2, pos, threshold);
    var aa = false;
    if (differs && (_antialiased(img1, x, y, width, height, a32, b32) || _antialiased(img2, x, y, width, height, b32, a32))) {
      differs = false;
      aa = true;
    }
    if (differs) count++;
    if (diff != null) {
      if (differs) {
        diff.setAll(pos, const [255, 0, 0, 255]);
      } else if (aa) {
        diff.setAll(pos, const [255, 255, 0, 255]);
      } else {
        final v = (255 + (img1[pos] * 0.29889531 + img1[pos + 1] * 0.58662247 + img1[pos + 2] * 0.11448223 - 255) * 0.1).round();
        diff.setAll(pos, [v, v, v, 255]);
      }
    }
  }
  return count;
}
