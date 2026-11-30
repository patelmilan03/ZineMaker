import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:zinemaker/bench/jpeg_bench.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';

void main() {
  test('A3 booklet pages are 2480 x 3508 px at 300 DPI', () {
    expect(mmToPx(210, 300), 2480);
    expect(mmToPx(297, 300), 3508);
  });

  test('synthetic photo is deterministic and opaque', () {
    final a = synthPhoto(64, 48, 7);
    final b = synthPhoto(64, 48, 7);
    expect(a, b);
    expect(synthPhoto(64, 48, 8), isNot(a));
    for (var i = 3; i < a.length; i += 4) {
      expect(a[i], 255);
    }
  });

  test('psnr: identical is 99, small error is high, big error is low', () {
    final a = synthPhoto(32, 32, 1);
    expect(psnr(a, Uint8List.fromList(a)), 99);
    final off = Uint8List.fromList([for (var i = 0; i < a.length; i++) i % 4 == 3 ? 255 : (a[i] + 2).clamp(0, 255)]);
    expect(psnr(a, off), greaterThan(40));
    final inv = Uint8List.fromList([for (var i = 0; i < a.length; i++) i % 4 == 3 ? 255 : 255 - a[i]]);
    expect(psnr(a, inv), lessThan(15));
  });

  for (final chroma in img.JpegChroma.values) {
    test('pure-Dart encoder ($chroma) writes a JPEG that decodes back close to the source', () {
      const w = 120, h = 90;
      final src = synthPhoto(w, h, 3);
      final out = DartJpegEncoder.encodeSync(src, w, h, quality: 92, chroma: chroma);
      expect(out.bytes.sublist(0, 2), [0xFF, 0xD8]);
      final decoded = img.decodeJpg(out.bytes)!;
      expect([decoded.width, decoded.height], [w, h]);
      final rgba = decoded.convert(numChannels: 4).getBytes(order: img.ChannelOrder.rgba);
      expect(psnr(src, rgba), greaterThan(30));
    });
  }
}
