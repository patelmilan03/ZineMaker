// Export: paper choice, a preview of the printed sheets, the PDF and the fold
// test sheet (the demo's ui/export.js). PDFs come from the M4 pipeline and
// are saved with Android's "Save to…" picker.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/quota.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/imposition.dart' show Imposition, impose, printInstructions, suppliesFor;
import '../../../domain/core/model.dart';
import '../../../domain/print/print_units.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/pdf/pdf_builder.dart';
import '../../../platform/render/render.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../tour/tour.dart';

String fmtSize(int bytes) => bytes > 1e6 ? '${(bytes / 1e6).toStringAsFixed(1)} MB' : '${math.max(1, (bytes / 1e3).round())} KB';

enum _Format {
  pdf('PDF to print', 'Export PDF'),
  jpeg('JPEG', 'Export JPEG'),
  png('PNG', 'Export PNG');

  const _Format(this.option, this.action);
  final String option;
  final String action;
}

class _Result {
  _Result(this.bytes, this.name, this.test, this.format);
  final _Format format;
  final Uint8List bytes;
  final String name;
  final bool test;
  bool saved = false;
  String? message;
}

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.zineId});

  final String zineId;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  _Result? _last;
  _Format _format = _Format.pdf;
  bool _running = false;
  bool _cancelled = false;
  double _progress = 0;
  int _exportsDone = 0; // bumps the quota box after each counted export
  String _progLabel = 'Preparing…';

  @override
  void initState() {
    super.initState();
    final z = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (z != null) ref.read(appServicesProvider).previews.load(imageIdsOf(z));
  }

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<void> _setPaper(Zine zine, Paper p) async {
    if (_running) return;
    if (!allowOrUpgrade(context, ref, 'paper.${p.key}')) return;
    if (zine.paper == p) return;
    await ref.read(libraryProvider.notifier).save(withPaper(zine, p).copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch));
    setState(() => _last = null);
  }

  Future<void> _run(Zine zine, {required bool test}) async {
    if (_running) return;
    // The tour's own export uses no free export, the first time only. On a
    // replay the button just ends the tour (D19).
    var free = false;
    if (!test && Tour.instance.onExportStep) {
      free = await Tour.instance.takeFreeExport();
      if (!free) return Tour.instance.finish();
    }
    if (!mounted) return;
    final pro = free || (ref.read(libraryProvider).value?.pro ?? false);
    final proService = ref.read(appServicesProvider).pro;
    if (!test && !pro && await proService.exportsLeftThisMonth(freeExportsPerMonth) <= 0) {
      if (!mounted) return;
      final back = resetDate(DateTime.now().millisecondsSinceEpoch).toLocal();
      const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
      toast(context, 'You’ve used your $freeExportsPerMonth free PDFs this month. They come back on ${back.day} ${months[back.month - 1]}, or unlock Pro.',
          error: true);
      openUpgrade(context, ref);
      return;
    }
    setState(() {
      _running = true;
      _cancelled = false;
      _progress = 0;
      _progLabel = 'Preparing…';
    });
    try {
      void progress(double f, String text) {
        if (!mounted) return;
        setState(() {
          _progress = f;
          if (!_cancelled) _progLabel = text;
        });
      }

      final format = test ? _Format.pdf : _format;
      final builder = ref.read(appServicesProvider).pdfBuilder();
      final images = format == _Format.pdf
          ? null
          : await builder.buildImages(zine, format == _Format.jpeg ? ImageFormat.jpeg : ImageFormat.png,
              isCancelled: () => _cancelled, onProgress: progress);
      final bytes = images?.bytes ?? (await builder.build(zine, test: test, isCancelled: () => _cancelled, onProgress: progress)).bytes;
      final name = images == null ? zinePdfFilename(zine, test: test) : imagesFilename(zine.name, zine.paper, format.name, zipped: images.zipped);
      if (!test && !pro) await proService.countExport();
      if (!mounted) return;
      setState(() {
        if (!test && !pro) _exportsDone++;
        _running = false;
        _last = _Result(bytes, name, test, format);
      });
      await _save();
      if (free) await Tour.instance.exported();
    } on ExportCancelled {
      if (mounted) {
        setState(() => _running = false);
        toast(context, 'Export cancelled');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _running = false);
        toast(context, e is ExportFailed ? e.message : 'Couldn’t make the export.', error: true);
      }
    }
  }

  Future<void> _save() async {
    final r = _last;
    if (r == null) return;
    final res = await ref.read(appServicesProvider).saver.save(r.bytes, r.name);
    if (!mounted) return;
    setState(() {
      r.saved = r.saved || res.ok;
      r.message = res.message;
    });
    if (res.ok) {
      toast(context, r.test ? 'Test sheet saved' : (r.format == _Format.pdf ? 'PDF saved' : (r.name.endsWith('.zip') ? 'Pictures saved' : 'Picture saved')));
    } else if (res.message != null && res.outcome.name == 'failed') {
      toast(context, res.message!, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider).value;
    final zine = lib?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final previews = ref.read(appServicesProvider).previews;
    final plan = impose(zine.format, zine.pageCount, zine.paper);
    final sheets = zine.format == ZineFormat.mini ? 1 : plan.sides.length ~/ 2;
    final steps = [
      ...printInstructions(zine.format).steps,
      zine.format == ZineFormat.mini
          ? 'Cut only the dashed line in the middle, then fold (see How to fold).'
          : 'Fold the stack in half and staple twice along the fold.',
    ];
    return Scaffold(
      body: ZmBackground(
        child: SafeArea(
          child: Stack(children: [
            Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  ZmIconButton(icon: 'back', label: 'Back', onPressed: () => Navigator.pop(context)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Export', style: zmTitle),
                      Text(zine.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zmSub),
                    ]),
                  ),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                  Text('${formatLabelOf(zine)} · ${zine.pageCount} pages · $sheets ${sheets == 1 ? 'sheet' : 'sheets'}',
                      style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 16, color: Zm.onBg)),
                  const SizedBox(height: 22),
                  const Text('Paper', style: zmH2),
                  const SizedBox(height: 12),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final p in papers.values)
                      ZmChip(
                        label: p.label,
                        sub: p.detail,
                        selected: p.key == zine.paper,
                        lockShown: !(lib?.isAllowed('paper.${p.key.key}') ?? false),
                        locked: !(lib?.isAllowed('paper.${p.key.key}') ?? false),
                        onPressed: () => _setPaper(zine, p.key),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  const Text('Pages change shape slightly between paper sizes; photos keep their framing.', style: zmNote),
                  const SizedBox(height: 22),
                  const Text('What prints', style: zmH2),
                  const SizedBox(height: 12),
                  LayoutBuilder(builder: (context, box) {
                    final single = plan.sides.length == 1;
                    final w = single ? math.min(560.0, box.maxWidth) : math.min(340.0, math.max(math.min(220.0, box.maxWidth), box.maxWidth / 2 - 8));
                    return Wrap(spacing: 12, runSpacing: 14, children: [
                      for (final side in plan.sides)
                        SizedBox(
                          width: w,
                          child: Column(children: [
                            AspectRatio(
                              aspectRatio: plan.sheetWidthMm / plan.sheetHeightMm,
                              child: RepaintBoundary(
                                child: CustomPaint(painter: SheetPainter(zine: zine, plan: plan, sideIndex: plan.sides.indexOf(side), previews: previews)),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              zine.format == ZineFormat.mini
                                  ? 'One side · cut the dashed line'
                                  : 'Sheet ${side.sheetIndex + 1} · ${side.side.key}',
                              style: zmSub,
                            ),
                          ]),
                        ),
                    ]);
                  }),
                  const SizedBox(height: 22),
                  const Text('Printer settings', style: zmH2),
                  const SizedBox(height: 8),
                  for (var i = 0; i < steps.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('${i + 1}. ${steps[i]}',
                          style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 15, color: Zm.onBg, height: 1.4)),
                    ),
                  _Supplies(items: suppliesFor(zine.format)),
                  LinkButton(label: 'How to fold', color: Zm.onBg, onPressed: () => openFoldHelp(context, zine)),
                  const SizedBox(height: 18),
                  if (!(lib?.pro ?? false)) ...[
                    _QuotaBox(key: ValueKey('quota-$_exportsDone')),
                    const SizedBox(height: 10),
                  ],
                  TourTarget(id: 'file-type', child: Segmented<_Format>(
                    key: const Key('export-format'),
                    label: 'File type',
                    options: [for (final f in _Format.values) SegOption(f, f.option)],
                    value: _format,
                    onChanged: (v) {
                      if (!_running) setState(() => _format = v);
                    },
                  )),
                  const SizedBox(height: 8),
                  Text(
                    _format == _Format.pdf
                        ? 'Print-ready sheets, folded and cut as shown above.'
                        : plan.sides.length == 1
                            ? 'The same printable sheet as the PDF, saved as one ${_format.option} picture.'
                            : 'The same sheets as the PDF, one ${_format.option} picture per side, saved together in a zip.',
                    style: zmNote,
                  ),
                  const SizedBox(height: 10),
                  TourTarget(id: 'export-pdf', child: ZmButton(
                    key: const Key('export-pdf'),
                    label: _format.action,
                    icon: 'download',
                    kind: ZmButtonKind.onDesk,
                    wide: true,
                    onPressed: _running ? null : () => _run(zine, test: false),
                  )),
                  if (_format == _Format.pdf) ...[
                    const SizedBox(height: 10),
                    ZmButton(
                      key: const Key('export-test'),
                      label: 'Print test sheet',
                      icon: 'fold',
                      kind: ZmButtonKind.secondary,
                      wide: true,
                      onPressed: _running ? null : () => _run(zine, test: true),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The test sheet has big page numbers instead of your content, so you can check the fold order on scrap paper first.',
                      style: zmNote,
                    ),
                  ],
                  if (_last != null) ...[const SizedBox(height: 14), _resultCard(_last!)],
                  const SizedBox(height: 14),
                  const PrivacyLine('Your export is made on this device. Your photos are never uploaded.'),
                ]),
              ),
            ]),
            if (_running) _overlay(),
          ]),
        ),
      ),
    );
  }

  Widget _resultCard(_Result r) => Container(
        key: const Key('export-result'),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Zm.surface, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          ZmIcon(r.saved ? 'check' : 'info', size: 20, color: Zm.ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r.test ? 'Fold test sheet' : r.format == _Format.pdf ? 'Print-ready PDF' : '${r.format.option} ${r.name.endsWith('.zip') ? 'sheets (zip)' : 'sheet'}'} · ${fmtSize(r.bytes.length)}', style: zmItemTitle),
              Text(r.saved ? r.name : (r.message ?? 'Not saved yet.'), style: zmItemSub),
            ]),
          ),
          ZmButton(label: r.saved ? 'Save again' : (r.format == _Format.pdf ? 'Save PDF' : (r.name.endsWith('.zip') ? 'Save zip' : 'Save picture')), icon: 'download', kind: ZmButtonKind.secondary, small: true, onPressed: _save),
        ]),
      );

  Widget _overlay() => Positioned.fill(
        child: ColoredBox(
          color: const Color(0x8C23222B),
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                width: 340,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: Zm.surface, borderRadius: BorderRadius.circular(22)),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Making your export', style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 18, color: Zm.ink)),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: _progress, minHeight: 8, color: Zm.ink, backgroundColor: Zm.surface3),
                  ),
                  const SizedBox(height: 10),
                  Text(_cancelled ? 'Stopping…' : _progLabel, style: zmItemTitle),
                  const SizedBox(height: 6),
                  const Text('Rendering every page at 300 DPI on this device. Large zines take a few seconds.', style: zmNoteInk),
                  const SizedBox(height: 14),
                  Align(
                    child: ZmButton(
                      label: 'Cancel',
                      kind: ZmButtonKind.secondary,
                      small: true,
                      onPressed: _cancelled ? null : () => setState(() => _cancelled = true),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// "N exports left this month" for free users.
class _QuotaBox extends ConsumerWidget {
  const _QuotaBox({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FutureBuilder<int>(
        future: ref.read(appServicesProvider).pro.exportsLeftThisMonth(freeExportsPerMonth),
        builder: (context, snap) {
          if (!snap.hasData) return const SizedBox(height: 40);
          final left = math.max(0, snap.data!);
          return Container(
            key: const Key('export-quota'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: Zm.surface, borderRadius: BorderRadius.circular(14)),
            child: Text('$left ${left == 1 ? 'export' : 'exports'} left this month', style: zmItemTitle),
          );
        },
      );
}

/// One printed sheet side: pages where they print, page-edge lines, page
/// number tags and the dashed cut (the demo's drawSheets).
class SheetPainter extends CustomPainter {
  SheetPainter({required this.zine, required this.plan, required this.sideIndex, required this.previews}) : super(repaint: previews);

  final Zine zine;
  final Imposition plan;
  final int sideIndex;
  final PreviewCache previews;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / plan.sheetWidthMm;
    final side = plan.sides[sideIndex];
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    for (final cell in side.cells) {
      canvas.save();
      if (cell.rotation == 180) {
        canvas.translate((cell.xMm + cell.widthMm) * k, (cell.yMm + cell.heightMm) * k);
        canvas.rotate(math.pi);
      } else {
        canvas.translate(cell.xMm * k, cell.yMm * k);
      }
      drawPage(canvas, zine, cell.page, k: k, target: RenderTarget.print, getImage: previews.peek);
      canvas.restore();
      final r = Rect.fromLTWH(cell.xMm * k + 0.5, cell.yMm * k + 0.5, cell.widthMm * k - 1, cell.heightMm * k - 1);
      canvas.drawRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0x40504C64));
      // page number tag
      const fs = 11.0;
      final tp = TextPainter(
        text: TextSpan(text: '${cell.page}', style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: fs, color: Colors.white)),
        textDirection: TextDirection.ltr,
      )..layout();
      final tw = tp.width + fs * 0.9;
      final tx = cell.xMm * k + 4;
      final ty = cell.rotation == 180 ? (cell.yMm + cell.heightMm) * k - fs * 1.6 - 4 : cell.yMm * k + 4;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(tx, ty, tw, fs * 1.6), const Radius.circular(fs * 0.8)),
        Paint()..color = const Color(0xD123222B),
      );
      tp.paint(canvas, Offset(tx + fs * 0.45, ty + (fs * 1.6 - tp.height) / 2));
    }
    final cut = Paint()
      ..color = Zm.cut
      ..strokeWidth = 2;
    for (final mark in side.marks) {
      final a = Offset(mark.x1Mm * k, mark.y1Mm * k);
      final b = Offset(mark.x2Mm * k, mark.y2Mm * k);
      final len = (b - a).distance;
      final dir = (b - a) / len;
      for (var d = 0.0; d < len; d += 10) {
        canvas.drawLine(a + dir * d, a + dir * math.min(d + 6, len), cut);
      }
    }
  }

  @override
  bool shouldRepaint(SheetPainter old) => !identical(old.zine, zine) || old.sideIndex != sideIndex;
}


/// Optional "what you'll need" list, closed until the user opens it.
class _Supplies extends StatefulWidget {
  const _Supplies({required this.items});

  final List<String> items;

  @override
  State<_Supplies> createState() => _SuppliesState();
}

class _SuppliesState extends State<_Supplies> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 15, color: Zm.onBg, height: 1.4);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LinkButton(
        key: const Key('supplies-toggle'),
        label: _open ? 'Hide what you’ll need' : 'What you’ll need (optional)',
        color: Zm.onBg,
        onPressed: () => setState(() => _open = !_open),
      ),
      if (_open)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final item in widget.items) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('• $item', style: style)),
          ]),
        ),
    ]);
  }
}
