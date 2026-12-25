// Print or share: the sheets as they print, then what to do with them. Print
// opens Android's print screen; a file can be saved or shared; single pages
// go out as pictures, and the whole zine as a video of its pages turning.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/pdf_saver.dart';
import '../../../data/services/posthog_setup.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/imposition.dart' show Imposition, impose, printInstructions, suppliesFor;
import '../../../domain/core/model.dart';
import '../../../domain/print/print_units.dart';
import '../../../platform/pdf/pdf_builder.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import '../../new_zine/widgets/details_screen.dart' show paperOptions;
import 'sheet_painter.dart';

String fmtSize(int bytes) => bytes > 1e6 ? '${(bytes / 1e6).toStringAsFixed(1)} MB' : '${math.max(1, (bytes / 1e3).round())} KB';

enum _Way { print, file, pictures, video }

enum _FileType {
  pdf('PDF'),
  jpeg('JPEG'),
  png('PNG');

  const _FileType(this.label);
  final String label;
}

class ExportScreen extends ConsumerStatefulWidget {
  const ExportScreen({super.key, required this.zineId});

  final String zineId;

  @override
  ConsumerState<ExportScreen> createState() => _ExportScreenState();
}

class _ExportScreenState extends ConsumerState<ExportScreen> {
  var _way = _Way.print;
  var _type = _FileType.pdf;
  int _side = 0;
  bool _running = false;
  bool _cancelled = false;
  double _progress = 0;
  String _label = '';
  // The last file made, reused until the zine or the choice changes.
  (Zine, _FileType, NamedFile)? _made;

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
    if (zine.paper == p) return;
    await ref.read(libraryProvider.notifier).save(withPaper(zine, p).copyWith(updatedAt: DateTime.now().millisecondsSinceEpoch));
  }

  /// Builds the file, or null when it was cancelled or failed (already said).
  Future<NamedFile?> _make(Zine zine, _FileType type, {bool test = false}) async {
    if (_running) return null;
    if (!test && _made != null && identical(_made!.$1, zine) && _made!.$2 == type) return _made!.$3;
    setState(() {
      _running = true;
      _cancelled = false;
      _progress = 0;
      _label = 'Getting pages ready';
    });
    void progress(double f, String text) {
      if (!mounted) return;
      setState(() {
        _progress = f;
        if (!_cancelled) _label = text;
      });
    }

    try {
      final builder = ref.read(appServicesProvider).pdfBuilder();
      final NamedFile file;
      if (type == _FileType.pdf) {
        final pdf = await builder.build(zine, test: test, isCancelled: () => _cancelled, onProgress: progress);
        file = (name: zinePdfFilename(zine, test: test), bytes: pdf.bytes);
      } else {
        final format = type == _FileType.jpeg ? ImageFormat.jpeg : ImageFormat.png;
        final images = await builder.buildImages(zine, format, isCancelled: () => _cancelled, onProgress: progress);
        file = (name: imagesFilename(zine.name, zine.paper, format.name, zipped: images.zipped), bytes: images.bytes);
      }
      if (!test) _made = (zine, type, file);
      return file;
    } on ExportCancelled {
      if (mounted) toast(context, 'Stopped. No file was made.');
    } catch (e) {
      debugPrint('[export] $e');
      if (mounted) toast(context, e is ExportFailed ? e.message : 'The file could not be made. Try a smaller paper size.', error: true);
    } finally {
      if (mounted) setState(() => _running = false);
    }
    return null;
  }

  PdfSaver get _device => ref.read(appServicesProvider).saver;

  void _say(SaveResult r, String done) {
    if (!mounted) return;
    if (r.ok) toast(context, done);
    if (r.outcome == SaveOutcome.failed) {
      appLog('zine export failed', level: PostHogLogSeverity.error);
      toast(context, r.message ?? 'That didn’t work.', error: true);
    }
  }

  void _exported(Zine zine, String method, _FileType type, {bool test = false}) => captureEvent('zine_exported', {
        'method': method,
        'file_type': type.name,
        'test_sheet': test,
        'format': zine.format.key,
        'page_count': zine.pageCount,
        'paper': zine.paper.key,
      });

  Future<void> _save(Zine zine, {bool test = false}) async {
    final type = test ? _FileType.pdf : _type;
    final file = await _make(zine, type, test: test);
    if (file == null) return;
    final r = await _device.save(file.bytes, file.name);
    if (r.ok) _exported(zine, 'save', type, test: test);
    _say(r, test ? 'Test sheet saved' : '${file.name} is saved, ${fmtSize(file.bytes.length)}.');
  }

  Future<void> _share(Zine zine) async {
    final file = await _make(zine, _type);
    if (file == null) return;
    final r = await _device.share([file]);
    if (r.ok) _exported(zine, 'share', _type);
    if (!r.ok) _say(r, '');
  }

  Future<void> _print(Zine zine) async {
    final file = await _make(zine, _FileType.pdf);
    if (file == null) return;
    final r = await _device.printPdf(file.bytes, file.name, paper: zine.paper.key, twoSided: zine.format == ZineFormat.booklet);
    if (!r.ok) return _say(r, '');
    _exported(zine, 'print', _FileType.pdf);
    if (mounted) await _printed(zine);
  }

  /// A booklet needs both sides of every sheet, which not every printer does
  /// by itself.
  void _startPrint(Zine zine) {
    if (zine.format == ZineFormat.mini) {
      unawaited(_print(zine));
      return;
    }
    _ask(
      title: 'Can your printer print both sides?',
      sub: 'A booklet needs both sides of every sheet.',
      main: ('Yes, by itself', () => _print(zine)),
      others: [
        ('No, one side at a time', () => _oneSide(zine)),
        ('Not sure, make a test sheet', () => _save(zine, test: true)),
      ],
    );
  }

  void _oneSide(Zine zine) => _ask(
        title: 'One side at a time',
        lines: const [
          'In the print screen, set two-sided to off and print only the odd pages: 1, 3, 5.',
          'Put the stack back in without changing its order. Turn it over the short edge, like turning a page.',
          'Then print the even pages: 2, 4, 6.',
        ],
        main: ('Open the print screen', () => _print(zine)),
        others: [('Try it with a test sheet first', () => _save(zine, test: true))],
      );

  Future<void> _printed(Zine zine) async => _ask(
        title: 'Did it print well?',
        sub: 'Every page should be whole, with nothing cut off.',
        main: (
          'Yes, help me fold it',
          () async {
            await ref.read(libraryProvider.notifier).setPrinted(zine.id, true);
            if (mounted) openFoldHelp(context, zine, thenFolded: true);
          }
        ),
        others: [
          ('It is too small or cut off', () => _tooSmall(zine)),
          ('Colours look wrong', () => _colours(zine)),
          ('Not printed yet', () {}),
        ],
      );

  void _tooSmall(Zine zine) => _ask(
        title: 'Too small or cut off',
        lines: [
          'The printer shrank the page. In the print screen, set the scale to 100% or actual size.',
          'Choose ${papers[zine.paper]!.label} and landscape. Turn off “Fit to page”.',
        ],
        main: ('Print again', () => _startPrint(zine)),
      );

  void _colours(Zine zine) => _ask(
        title: 'Colours look wrong',
        lines: const [
          'Low ink fades one colour first. Print a test page from the printer to see which one.',
          'Or lean into it: choose black and white in the print screen. It looks good on any printer.',
        ],
        main: ('Print again', () => _startPrint(zine)),
      );

  void _ask({
    required String title,
    String? sub,
    List<String> lines = const [],
    required (String, FutureOr<void> Function()) main,
    List<(String, FutureOr<void> Function())> others = const [],
  }) {
    showZmSheet<void>(
      context,
      title: title,
      sub: sub,
      builder: (ctx) {
        void go(FutureOr<void> Function() f) {
          Navigator.pop(ctx);
          f();
        }

        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(l)),
          const SizedBox(height: 6),
          ZmButton(label: main.$1, wide: true, onPressed: () => go(main.$2)),
          for (final (label, f) in others)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: ZmButton(label: label, kind: ZmButtonKind.secondary, wide: true, onPressed: () => go(f)),
            ),
        ]);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final zine = ref.watch(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final plan = impose(zine.format, zine.pageCount, zine.paper);
    final mini = zine.format == ZineFormat.mini;
    final sheets = mini ? 1 : plan.sides.length ~/ 2;
    final paper = papers[zine.paper]!.label;
    Widget heading(String t) => Padding(padding: const EdgeInsets.only(top: 26, bottom: 10), child: Text(t, style: zmH2));
    return PopScope(
      canPop: !_running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _cancelled = true);
      },
      child: Stack(children: [
        ZmPaperScreen(
          title: 'Print or share',
          bar: switch (_way) {
            _Way.print => ZmButton(key: const Key('export-print'), label: 'Print', wide: true, onPressed: () => _startPrint(zine)),
            _Way.file => Row(children: [
                Expanded(child: ZmButton(key: const Key('export-share'), label: 'Share', kind: ZmButtonKind.secondary, wide: true, onPressed: () => _share(zine))),
                const SizedBox(width: 10),
                Expanded(flex: 2, child: ZmButton(key: const Key('export-pdf'), label: 'Save the ${_type.label}', wide: true, onPressed: () => _save(zine))),
              ]),
            _Way.pictures =>
              ZmButton(key: const Key('export-pictures'), label: 'Pick the pages', wide: true, onPressed: () => openPictures(context, zine.id)),
            _Way.video => ZmButton(key: const Key('export-video'), label: 'Set up the video', wide: true, onPressed: () => openVideo(context, zine.id)),
          },
          children: [
            Text(zine.name, style: zmH1),
            const SizedBox(height: 4),
            Text(mini ? 'Mini-zine, 8 pages, one $paper sheet' : 'Booklet, ${zine.pageCount} pages, $sheets $paper ${sheets == 1 ? 'sheet' : 'sheets'}', style: zmNoteInk),
            const SizedBox(height: 14),
            _sheet(zine, plan),
            const SizedBox(height: 18),
            for (final (i, row) in [
              [(_Way.print, 'print', 'Print', 'From this phone'), (_Way.file, 'share', 'Share', 'Send or save a file')],
              [(_Way.pictures, 'image', 'Pictures', 'One per page'), (_Way.video, 'video', 'Flip video', 'Pages turning')],
            ].indexed)
              Padding(
                padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                child: IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (j, (way, icon, title, text)) in row.indexed) ...[
                      if (j > 0) const SizedBox(width: 8),
                      Expanded(
                        child: OptionCard(key: Key('way-${way.name}'), icon: icon, title: title, text: text, selected: _way == way, onTap: () => setState(() => _way = way)),
                      ),
                    ],
                  ]),
                ),
              ),
            if (_way == _Way.file) ...[
              const SizedBox(height: 14),
              Text('File type', style: zmLabel),
              const SizedBox(height: 6),
              Segmented<_FileType>(
                key: const Key('export-format'),
                label: 'File type',
                options: [for (final t in _FileType.values) SegOption(t, t.label)],
                value: _type,
                onChanged: (t) => setState(() => _type = t),
              ),
              const SizedBox(height: 8),
              Text(
                _type == _FileType.pdf
                    ? 'Best for printing at home or at a copy shop.'
                    : plan.sides.length == 1
                        ? 'The same printable sheet, as one picture.'
                        : 'The same sheets, one picture per side, together in a zip.',
                style: zmNoteInk,
              ),
              const SizedBox(height: 8),
              Text('Your zine is saved only in this app, and uninstalling or clearing its data deletes it. Keep the file as your copy.', style: zmNoteInk),
            ],
            if (_way == _Way.print || _way == _Way.file) ...[
              heading('Paper'),
              Segmented<Paper>(label: 'Paper size', options: paperOptions, value: zine.paper, onChanged: (p) => _setPaper(zine, p)),
              heading('In the print screen'),
              for (final (i, s) in [
                ...printInstructions(zine.format).steps,
                mini ? 'Cut only the dashed line in the middle, then fold.' : 'Fold the stack in half and staple twice along the fold.',
              ].indexed)
                Padding(padding: const EdgeInsets.only(bottom: 6), child: Text('${i + 1}. $s', style: zmBody.copyWith(fontSize: 16))),
              _Supplies(items: suppliesFor(zine.format)),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: ZmButton(key: const Key('export-test'), label: 'Test sheet', kind: ZmButtonKind.secondary, wide: true, onPressed: () => _save(zine, test: true))),
                const SizedBox(width: 10),
                Expanded(child: ZmButton(label: 'How to fold', kind: ZmButtonKind.secondary, wide: true, onPressed: () => openFoldHelp(context, zine))),
              ]),
              const SizedBox(height: 8),
              Text('The test sheet has big page numbers, to try the folding on scrap paper.', style: zmNoteInk),
            ],
          ],
        ),
        if (_running) _overlay(),
      ]),
    );
  }

  /// The sheet that prints; a booklet's sides one after another.
  Widget _sheet(Zine zine, Imposition plan) {
    final previews = ref.read(appServicesProvider).previews;
    final at = _side % plan.sides.length;
    final side = plan.sides[at];
    return Column(children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: AspectRatio(
          aspectRatio: plan.sheetWidthMm / plan.sheetHeightMm,
          child: DecoratedBox(
            decoration: BoxDecoration(boxShadow: [BoxShadow(color: Zm.shadow.withValues(alpha: 0.25), blurRadius: 18, offset: const Offset(0, 6))]),
            child: RepaintBoundary(child: CustomPaint(painter: SheetPainter(zine: zine, plan: plan, sideIndex: at, previews: previews))),
          ),
        ),
      ),
      if (plan.sides.length > 1)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Sheet ${side.sheetIndex + 1}, ${side.side.key}', style: zmNoteInk),
          LinkButton(label: 'Next side', color: Zm.text, onPressed: () => setState(() => _side = at + 1)),
        ])
      else
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('One side. Cut the dashed line.', style: zmNoteInk)),
    ]);
  }

  Widget _overlay() => Positioned.fill(
        child: Material(
          color: Zm.shadow.withValues(alpha: 0.6),
          child: Center(
            child: Semantics(
              liveRegion: true,
              child: Container(
                width: 340,
                padding: const EdgeInsets.all(20),
                decoration: Zm.panelBox(),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Making your file', style: zmH1),
                  const SizedBox(height: 14),
                  LinearProgressIndicator(value: _progress, minHeight: 14, color: Zm.solid, backgroundColor: Zm.subtle),
                  const SizedBox(height: 10),
                  Text(_cancelled ? 'Stopping' : _label, style: zmItemTitle),
                  const SizedBox(height: 14),
                  ZmButton(label: 'Cancel', kind: ZmButtonKind.secondary, wide: true, onPressed: _cancelled ? null : () => setState(() => _cancelled = true)),
                ]),
              ),
            ),
          ),
        ),
      );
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
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        LinkButton(
          key: const Key('supplies-toggle'),
          label: _open ? 'Hide what you’ll need' : 'What you’ll need',
          color: Zm.text,
          onPressed: () => setState(() => _open = !_open),
        ),
        if (_open)
          for (final item in widget.items) Padding(padding: const EdgeInsets.only(bottom: 4, left: 6), child: Text(item, style: zmBody.copyWith(fontSize: 16))),
      ]);
}
