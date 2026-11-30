// Entry point for the JPEG encoder benchmark (D3a). Run on a real phone:
//   flutter run --profile -t lib/bench/jpeg_bench_main.dart
// Full steps: docs/m4-jpeg-benchmark.md.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../platform/jpeg/jpeg_encoder.dart';
import 'jpeg_bench.dart';

void main() => runApp(const MaterialApp(home: JpegBenchScreen()));

const _encoders = <JpegEncoder>[
  AndroidJpegEncoder(),
  DartJpegEncoder(),
];

class JpegBenchScreen extends StatefulWidget {
  const JpegBenchScreen({super.key});

  @override
  State<JpegBenchScreen> createState() => _JpegBenchScreenState();
}

class _JpegBenchScreenState extends State<JpegBenchScreen> {
  BenchSources? _sources;
  Map<String, Object?>? _device;
  final _runs = <EncoderRun>[];
  String _status = 'Preparing source photos…';
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final device = await AndroidJpegEncoder.channel.invokeMapMethod<String, Object?>('deviceInfo');
    final sources = await BenchSources.create();
    if (!mounted) return;
    setState(() {
      _device = device;
      _sources = sources;
      _busy = false;
      _status = 'Ready: ${sources.widthPx}×${sources.heightPx} px pages, $benchPageCount pages per run.';
    });
  }

  Future<void> _run(List<JpegEncoder> encoders) async {
    setState(() => _busy = true);
    for (final e in encoders) {
      final run = await runEncoder(_sources!, e, onProgress: (d, t) {
        if (mounted) setState(() => _status = '${e.name}: page $d of $t');
      });
      debugPrint('JPEGBENCH ${jsonEncode(run.toJson()..remove('pages'))}');
      if (!mounted) return;
      setState(() => _runs.add(run));
    }
    setState(() {
      _busy = false;
      _status = 'Done. Tap "Copy results" and paste them in the thread.';
    });
  }

  String get _resultsJson => const JsonEncoder.withIndent(' ').convert({
        'device': _device,
        'runs': _runs.map((r) => r.toJson()).toList(),
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('JPEG encoder benchmark')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(_status),
          if (_device != null) Text('${_device!['manufacturer']} ${_device!['model']} · Android API ${_device!['sdkInt']}'),
          const SizedBox(height: 12),
          for (final e in _encoders)
            FilledButton(
              onPressed: _busy ? null : () => _run([e]),
              child: Text('Run ${e.name}'),
            ),
          OutlinedButton(
            onPressed: _busy || _runs.isEmpty
                ? null
                : () => Clipboard.setData(ClipboardData(text: _resultsJson)),
            child: const Text('Copy results'),
          ),
          const SizedBox(height: 12),
          for (final r in _runs) _RunSummary(r),
        ],
      ),
    );
  }
}

class _RunSummary extends StatelessWidget {
  const _RunSummary(this.run);
  final EncoderRun run;

  @override
  Widget build(BuildContext context) {
    final j = run.toJson();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          '${run.encoder}${run.runIndexSinceLaunch == 0 ? '' : '  (not first run: memory reading is less clean)'}\n'
          'total encode ${j['totalEncodeMs']} ms · median page ${j['medianPageMs']} ms · max ${j['maxPageMs']} ms\n'
          'peak RSS ${j['peakRssMb']} MB (+${j['peakOverBaselineMb']} MB over start)\n'
          '${j['meanPageKb']} KB per page · PSNR mean ${j['meanPsnrDb']} dB, min ${j['minPsnrDb']} dB',
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
        ),
      ),
    );
  }
}
