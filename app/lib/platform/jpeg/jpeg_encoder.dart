// JPEG encoders for print pages (D3a: dart:ui encodes PNG but not JPEG).
// Two candidates are benchmarked on a real phone before one is picked:
// the pure-Dart `image` package and Android's Bitmap.compress over a
// method channel (MainActivity.kt).
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;

/// Result of encoding one page. [encodeMicros] is the time spent in the
/// encoder itself, without copying pixels between isolates or over the
/// channel; the caller measures the full wall time around [JpegEncoder.encode].
class EncodedJpeg {
  const EncodedJpeg(this.bytes, this.encodeMicros);
  final Uint8List bytes;
  final int encodeMicros;
}

abstract interface class JpegEncoder {
  String get name;

  /// Encodes opaque RGBA pixels (as from `Image.toByteData(rawRgba)`).
  /// Runs off the UI thread.
  Future<EncodedJpeg> encode(Uint8List rgba, int width, int height, {required int quality});
}

/// Pure Dart (`package:image`), run in a short-lived background isolate.
/// [chroma] defaults to 4:2:0, which is what Android and browsers use;
/// the package's own default is 4:4:4 (bigger files, slower).
class DartJpegEncoder implements JpegEncoder {
  const DartJpegEncoder({this.chroma = img.JpegChroma.yuv420});

  final img.JpegChroma chroma;

  @override
  String get name => chroma == img.JpegChroma.yuv420 ? 'dart-image-420' : 'dart-image-444';

  @override
  Future<EncodedJpeg> encode(Uint8List rgba, int width, int height, {required int quality}) {
    final chroma = this.chroma;
    return Isolate.run(() => encodeSync(rgba, width, height, quality: quality, chroma: chroma));
  }

  static EncodedJpeg encodeSync(
    Uint8List rgba,
    int width,
    int height, {
    required int quality,
    img.JpegChroma chroma = img.JpegChroma.yuv420,
  }) {
    final watch = Stopwatch()..start();
    final image = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    final bytes = img.encodeJpg(image, quality: quality, chroma: chroma);
    return EncodedJpeg(bytes, watch.elapsedMicroseconds);
  }
}

/// Android's `Bitmap.compress` (libjpeg-turbo), on a native background thread.
class AndroidJpegEncoder implements JpegEncoder {
  const AndroidJpegEncoder();

  static const channel = MethodChannel('zinemaker/jpeg');

  @override
  String get name => 'android-bitmap';

  @override
  Future<EncodedJpeg> encode(Uint8List rgba, int width, int height, {required int quality}) async {
    final reply = await channel.invokeMapMethod<String, Object?>('encodeRgba', {
      'width': width,
      'height': height,
      'quality': quality,
      'rgba': rgba,
    });
    return EncodedJpeg(reply!['jpeg']! as Uint8List, reply['nativeMicros']! as int);
  }
}
