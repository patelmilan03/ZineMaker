// On-device export check for M4's "done when": a 20-page A3 booklet exports
// on a real phone. Not part of the app. Run in profile mode:
//   flutter run --profile -t lib/bench/export_check_main.dart
//
// Photos are camera-sized synthetic JPEGs (12 MP, made on the device with the
// Android encoder) under the golden test-image ids, so the zine is the web's
// golden booklet pattern (D14e) on A3 with phone-sized originals.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../domain/core/config.dart';
import '../domain/print/print_units.dart';
import '../platform/images/images.dart';
import '../platform/jpeg/jpeg_encoder.dart';
import '../platform/pdf/pdf_builder.dart';
import 'golden_cases.dart';
import 'jpeg_bench.dart' show synthPhoto;

void main() => runApp(const MaterialApp(home: ExportCheckScreen()));

const _photoSizes = {
  'portrait.png': (3024, 4032),
  'landscape.png': (4032, 3024),
  'square.png': (3000, 3000),
  'small.png': (400, 300), // keeps the low-resolution case
};

/// Camera-sized synthetic JPEGs under the golden test-image ids. Top-level so
/// the isolate closure captures nothing but the sizes (a closure inside a
/// State method would try to send the State to the isolate and fail).
Future<MemoryImageStore> _makeTestPhotos() async {
  final store = MemoryImageStore();
  var seed = 3;
  for (final e in _photoSizes.entries) {
    final (w, h) = e.value;
    final s = seed++;
    final rgba = await Isolate.run(() => synthPhoto(w, h, s));
    final jpeg = await const AndroidJpegEncoder().encode(rgba, w, h, quality: 92);
    await store.putImage(ImageRecord(id: e.key, zineId: 'check', bytes: jpeg.bytes, preview: jpeg.bytes, w: w, h: h, pw: w, ph: h, createdAt: 0));
  }
  return store;
}

class ExportCheckScreen extends StatefulWidget {
  const ExportCheckScreen({super.key});

  @override
  State<ExportCheckScreen> createState() => _ExportCheckScreenState();
}

class _ExportCheckScreenState extends State<ExportCheckScreen> {
  String _status = 'Making 12 MP test photos…';
  String? _result;
  bool _busy = true;
  MemoryImageStore? _store;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    try {
      final store = await _makeTestPhotos();
      if (!mounted) return;
      setState(() {
        _store = store;
        _busy = false;
        _status = 'Ready.';
      });
    } catch (e) {
      debugPrint('EXPORTCHECK prepare failed: $e');
      if (mounted) setState(() => _status = 'Failed to make test photos: $e');
    }
  }

  Future<void> _run() async {
    setState(() => _busy = true);
    final zine = filledZine('Field Notes A3', ZineFormat.booklet, 20, Paper.a3);
    final builder = PdfBuilder(images: PrintImages(_store!));
    final rssStart = ProcessInfo.currentRss;
    var peak = rssStart;
    final sampler = Timer.periodic(const Duration(milliseconds: 20), (_) => peak = math.max(peak, ProcessInfo.currentRss));
    final watch = Stopwatch()..start();
    final marks = <String, int>{};
    try {
      final built = await builder.build(zine, onProgress: (f, label) {
        marks.putIfAbsent(label, () => watch.elapsedMilliseconds);
        if (mounted) setState(() => _status = '$label (${(f * 100).round()}%)');
      });
      final totalMs = watch.elapsedMilliseconds;
      sampler.cancel();
      final dir = await const MethodChannel('zinemaker/jpeg').invokeMethod<String>('externalFilesDir');
      final path = '$dir/${zinePdfFilename(zine, test: false)}';
      File(path).writeAsBytesSync(built.bytes);
      final placingAt = marks['Placing pages on sheets'] ?? totalMs;
      final savingAt = marks['Saving PDF…'] ?? totalMs;
      final result = {
        'zine': '20-page booklet, A3, ${zine.pages.where((p) => p.photo != null).length} photo pages',
        'totalMs': totalMs,
        'renderAndEncodeMs': placingAt,
        'placeMs': savingAt - placingAt,
        'saveMs': totalMs - savingAt,
        'rssStartMb': (rssStart / 1048576).round(),
        'peakRssMb': (peak / 1048576).round(),
        'pdfMb': double.parse((built.bytes.length / 1048576).toStringAsFixed(1)),
        'sheets': built.sheets,
        'sides': built.sides,
        'path': path,
      };
      debugPrint('EXPORTCHECK ${jsonEncode(result)}');
      setState(() {
        _result = const JsonEncoder.withIndent(' ').convert(result);
        _status = 'Done.';
      });
    } catch (e) {
      sampler.cancel();
      debugPrint('EXPORTCHECK failed: $e');
      setState(() => _status = 'Failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('A3 export check')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_status),
          const SizedBox(height: 12),
          FilledButton(onPressed: _busy ? null : _run, child: const Text('Export 20-page A3 booklet')),
          if (_result != null) ...[
            OutlinedButton(onPressed: () => Clipboard.setData(ClipboardData(text: _result!)), child: const Text('Copy results')),
            Text(_result!, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ],
        ],
      ),
    );
  }
}
