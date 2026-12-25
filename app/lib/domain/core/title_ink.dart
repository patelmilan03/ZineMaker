// Black or white for a cover title written straight on a photo (#249).
// Ported line for line from web/src/core/titleink.ts.
import 'dart:math' as math;

import 'model.dart';

double _linear(int v) {
  final s = v / 255;
  return s <= 0.04045 ? s / 12.92 : math.pow((s + 0.055) / 1.055, 2.4).toDouble();
}

/// Mean relative luminance of opaque RGBA pixels, 0 (black) to 1 (white).
double meanLuminance(List<int> rgba) {
  var sum = 0.0;
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    sum += 0.2126 * _linear(rgba[i]) + 0.7152 * _linear(rgba[i + 1]) + 0.0722 * _linear(rgba[i + 2]);
  }
  return rgba.length < 4 ? 0 : sum / (rgba.length ~/ 4);
}

/// Whichever of black and white has the higher WCAG contrast with that brightness.
TitleInk inkOn(double luminance) =>
    (luminance + 0.05) / 0.05 > 1.05 / (luminance + 0.05) ? TitleInk.black : TitleInk.white;
