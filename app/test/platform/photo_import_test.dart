import 'dart:typed_data';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/platform/images/images.dart';
import 'package:zinemaker/platform/images/photo_import.dart';
import 'package:zinemaker/platform/images/preview_cache.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';
import 'package:zinemaker/platform/samples/sample_art.dart';

void main() {
  final importer = PhotoImporter(encoder: const DartJpegEncoder(), now: () => 7);

  test('an imported photo keeps its original bytes and gets a 1600 px preview', () async {
    final bytes = await File('../shared/test-images/portrait.png').readAsBytes();
    final rec = await importer.importBytes(bytes, 'z1');
    expect(rec.bytes, bytes, reason: 'original stored untouched');
    expect((rec.w, rec.h), (1200, 1600));
    expect((rec.pw, rec.ph), (1200, 1600), reason: 'never upscaled');
    expect(rec.zineId, 'z1');
    final preview = await decodeScaled(rec.preview, rec.pw, rec.ph);
    expect(preview.width, 1200);
  });

  test('large photos get a smaller preview', () async {
    final art = await generateArt(SampleStyle.riso, 2000, 3000, 3);
    final rec = await importer.importImage(art, 'z1', quality: 90);
    expect((rec.w, rec.h), (2000, 3000));
    expect((rec.pw, rec.ph), (1067, 1600));
  });

  test('something that is not an image is refused with a clear message', () async {
    expect(
      () => importer.importBytes(Uint8List.fromList([1, 2, 3, 4]), 'z1'),
      throwsA(isA<PhotoImportError>().having((e) => e.message, 'message', contains('couldn’t be opened'))),
    );
  });

  test('preview cache decodes once and reports the average colour', () async {
    final rec = await importer.importImage(await generateArt(SampleStyle.night, 400, 600, 11), 'z1');
    final store = MemoryImageStore();
    await store.putImage(rec);
    final cache = PreviewCache((id) async {
      final r = await store.getImage(id);
      return r == null ? null : PreviewData(r.preview, w: r.w, h: r.h, pw: r.pw, ph: r.ph);
    });
    expect(cache.peek(rec.id), isNull);
    await cache.load([rec.id]);
    final src = cache.peek(rec.id)!;
    expect((src.w, src.h), (400.0, 600.0));
    final c = cache.averageColor(rec.id)!;
    expect(c.b, greaterThan(c.g), reason: 'a night sky is blue-ish');
  });

  test('every sample style draws', () async {
    for (final s in SampleStyle.values) {
      final ui.Image img = await generateArt(s, 120, 160, 5);
      expect((img.width, img.height), (120, 160));
    }
  });
}
