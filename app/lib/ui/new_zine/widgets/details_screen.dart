// New zine, details: name, format, page style, paper and background.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/starters.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/imposition.dart' show pageSize, sheetCount;
import '../../../domain/core/model.dart';
import '../../../domain/editing/text_rules.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';

String _short(double v) => ((v * 100).round() / 100 * 10).round().toString().replaceFirstMapped(RegExp(r'(\d)$'), (m) => m[1] == '0' ? '' : '.${m[1]}');

/// "2 sheets. Finished page 14.9 by 21 cm."
String sizeNote(ZineFormat format, int pageCount, Paper paper) {
  final page = pageSize(format, paper);
  final sheets = sheetCount(format, pageCount);
  final (unit, perMm) = paper == Paper.letter ? ('in', 1 / 25.4) : ('cm', 0.1);
  return '$sheets ${sheets == 1 ? 'sheet' : 'sheets'}. Finished page ${_short(page.widthMm * perMm)} by ${_short(page.heightMm * perMm)} $unit.';
}

/// The paper sizes in one row, with short names.
List<SegOption<Paper>> get paperOptions => [for (final p in papers.values) SegOption(p.key, p.key == Paper.letter ? 'Letter' : p.label)];

class DetailsScreen extends ConsumerStatefulWidget {
  const DetailsScreen({super.key, this.starter});

  /// Null for empty pages.
  final Starter? starter;

  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen> {
  late final _name = TextEditingController(text: widget.starter?.title);
  var _format = ZineFormat.mini;
  var _pageCount = 8;
  var _paper = defaultPaper;
  var _background = PatternKey.none;
  var _photosOnly = false;
  bool _creating = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() => _creating = true);
    final services = ref.read(appServicesProvider);
    try {
      final blank = createZine(CreateZineOptions(
        format: _format,
        pageCount: _pageCount,
        paper: _paper,
        name: filterPrintable(_name.text).text,
        background: _background,
      ));
      final zine = switch (widget.starter) {
        final starter? => await keepArt(startWith(blank, starter), images: services.images, importer: services.importer),
        null => _photosOnly ? photoTemplate(blank) : blank,
      };
      await ref.read(libraryProvider.notifier).add(zine);
      if (mounted) await openEditor(context, zine.id, fresh: true);
    } catch (e) {
      debugPrint('[new] $e');
      if (mounted) {
        setState(() => _creating = false);
        toast(context, 'Couldn’t make the zine.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    void pick(ZineFormat f) => setState(() {
          _format = f;
          if (f == ZineFormat.mini) _pageCount = 8;
        });
    Widget heading(String t) => Padding(padding: const EdgeInsets.only(top: 26, bottom: 10), child: Text(t, style: zmH2));
    return ZmPaperScreen(
      title: widget.starter?.name ?? 'New zine',
      bar: ZmButton(key: const Key('create'), label: 'Make this zine', wide: true, onPressed: _creating ? null : _create),
      children: [
        Text('Name', style: zmLabel),
        const SizedBox(height: 6),
        TextField(
          key: const Key('new-title'),
          controller: _name,
          maxLength: textLimits.title,
          textCapitalization: TextCapitalization.sentences,
          style: zmField,
          decoration: zmFieldDecoration(hint: 'Untitled zine'),
        ),
        const SizedBox(height: 6),
        Text('Printed on the cover. You can change it later.', style: zmNoteInk),
        heading('Format'),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: OptionCard(
                icon: 'fold',
                title: 'Mini-zine',
                text: '8 pages, one sheet, one cut',
                selected: _format == ZineFormat.mini,
                onTap: () => pick(ZineFormat.mini),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OptionCard(
                icon: 'book',
                title: 'Booklet',
                text: 'Folded and stapled',
                selected: _format == ZineFormat.booklet,
                onTap: () => pick(ZineFormat.booklet),
              ),
            ),
          ]),
        ),
        if (_format == ZineFormat.booklet) ...[
          const SizedBox(height: 14),
          Text('Pages', style: zmLabel),
          const SizedBox(height: 6),
          Segmented<int>(
            label: 'Number of pages',
            options: [for (final n in formats[ZineFormat.booklet]!.pageCounts) SegOption(n, '$n')],
            value: _pageCount,
            onChanged: (n) => setState(() => _pageCount = n),
          ),
        ],
        if (widget.starter == null) ...[
          heading('Pages hold'),
          Segmented<bool>(
            key: const Key('page-style'),
            label: 'Pages hold',
            options: const [SegOption(false, 'Photos and words'), SegOption(true, 'Full-page photos')],
            value: _photosOnly,
            onChanged: (v) => setState(() => _photosOnly = v),
          ),
          const SizedBox(height: 8),
          Text(
            _photosOnly
                ? 'Every page is one photo, edge to edge, covers included. Home printers leave a thin white edge.'
                : 'Photo pages and word pages take turns. You can change any page later.',
            style: zmNoteInk,
          ),
        ],
        heading('Paper'),
        Segmented<Paper>(label: 'Paper size', options: paperOptions, value: _paper, onChanged: (p) => setState(() => _paper = p)),
        const SizedBox(height: 8),
        Text(sizeNote(_format, _pageCount, _paper), style: zmNoteInk),
        heading('Behind the pages'),
        Segmented<PatternKey>(
          label: 'Page background',
          options: [for (final p in background.patterns.values) SegOption(p.key, p.label)],
          value: _background,
          onChanged: (p) => setState(() => _background = p),
        ),
      ],
    );
  }
}
