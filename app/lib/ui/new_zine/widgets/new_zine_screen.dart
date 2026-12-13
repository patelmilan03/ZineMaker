// New zine: format, page count, paper, background and title (the demo's
// ui/newzine.js).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/imposition.dart' show sheetSize, pageSize, sheetCount;
import '../../../domain/core/model.dart';
import '../../../domain/editing/text_rules.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/background_widgets.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../tour/tour.dart';
import '../../fold/diagrams.dart';

String _fmt(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toStringAsFixed(0) : r.toString();
}

/// "2 sheets of 297 × 210 mm, finished pages 105 × 148.5 mm."
String sizeNote(ZineFormat format, int pageCount, Paper paper) {
  final sheet = sheetSize(paper);
  final page = pageSize(format, paper);
  final sheets = sheetCount(format, pageCount);
  final inches = paper == Paper.letter;
  final pageText = inches
      ? '${_fmt(page.widthMm / 25.4)} × ${_fmt(page.heightMm / 25.4)} in'
      : '${_fmt(page.widthMm)} × ${_fmt(page.heightMm)} mm';
  final sheetText = inches ? '11 × 8.5 in' : '${_fmt(sheet.widthMm)} × ${_fmt(sheet.heightMm)} mm';
  return '$sheets ${sheets == 1 ? 'sheet' : 'sheets'} of $sheetText, finished pages $pageText.';
}

class NewZineScreen extends ConsumerStatefulWidget {
  const NewZineScreen({super.key});

  @override
  ConsumerState<NewZineScreen> createState() => _NewZineScreenState();
}

class _NewZineScreenState extends ConsumerState<NewZineScreen> {
  var _format = ZineFormat.mini;
  var _pageCount = 8;
  var _paper = defaultPaper;
  var _background = PatternKey.none;
  var _photosOnly = false; // the "Full-screen photos" template
  final _name = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // The tour fills the form in the way Field Notes was made.
    if (Tour.instance.active) {
      _paper = Paper.letter;
      _name.text = 'Field Notes';
    }
  }

  Future<void> _create() async {
    // In the tour, Create opens the ready-made Field Notes: nothing is made
    // and the free zine slot stays free.
    final tourZine = Tour.instance.active ? Tour.instance.fieldId : null;
    if (tourZine != null) return openEditor(context, tourZine, replace: true);
    if (!createOrUpgrade(context, ref)) return;
    setState(() => _creating = true);
    try {
      final plain = createZine(CreateZineOptions(
        format: _format,
        pageCount: _pageCount,
        paper: _paper,
        name: filterPrintable(_name.text).text,
        background: _background,
      ));
      final zine = _photosOnly ? photoTemplate(plain) : plain;
      await ref.read(libraryProvider.notifier).add(zine);
      if (mounted) await openEditor(context, zine.id, replace: true);
    } catch (e) {
      if (mounted) {
        setState(() => _creating = false);
        toast(context, 'Couldn’t create the zine.', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(libraryProvider).value;
    bool allowed(String f) => state?.isAllowed(f) ?? false;
    return Scaffold(
      body: ZmBackground(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(children: [
                ZmIconButton(icon: 'back', label: 'Back', onPressed: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                const Text('New zine', style: zmTitle),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
                const Text('Format', style: zmH2),
                const SizedBox(height: 12),
                TourTarget(
                    id: 'format',
                    child: _formatCard(ZineFormat.mini, 'Mini-zine', 'One sheet, 8 small pages. Fold it, make one cut, no staples.', miniCardDiagram())),
                const SizedBox(height: 12),
                _formatCard(ZineFormat.booklet, 'Stapled booklet', 'Sheets folded in half and stapled on the fold. Pages come in fours.',
                    bookletCardDiagram()),
                if (_format == ZineFormat.booklet) ...[
                  const SizedBox(height: 14),
                  const Text('Pages', style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: Zm.onBg)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final n in formats[ZineFormat.booklet]!.pageCounts)
                      ZmChip(
                        label: '$n pages',
                        selected: n == _pageCount,
                        lockShown: !allowed('pages.$n'),
                        locked: !allowed('pages.$n'),
                        onPressed: () {
                          if (!allowOrUpgrade(context, ref, 'pages.$n')) return;
                          setState(() => _pageCount = n);
                        },
                      ),
                  ]),
                ],
                const SizedBox(height: 18),
                const Text('More formats coming soon',
                    style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: Zm.onBg2)),
                const SizedBox(height: 10),
                Row(children: [
                  for (final (k, label) in const [('accordion', 'Accordion'), ('poster', 'Poster zine'), ('folio', 'Single folio')])
                    Expanded(child: _soonCard(k, label)),
                ]),
                const SizedBox(height: 22),
                const Text('Template', style: zmH2),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final (photos, label) in const [(false, 'Photos and text'), (true, 'Full-screen photos')])
                    ZmChip(label: label, selected: photos == _photosOnly, onPressed: () => setState(() => _photosOnly = photos)),
                ]),
                const SizedBox(height: 8),
                Text(
                  _photosOnly
                      ? 'Every page is one photo, edge to edge, front and back covers included. Home printers leave a thin white edge; a print shop can trim it.'
                      : 'Photo pages and text pages with margins. You can change any page later.',
                  style: zmNote,
                ),
                const SizedBox(height: 22),
                const Text('Paper', style: zmH2),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final p in papers.values)
                    ZmChip(
                      label: p.label,
                      sub: p.detail,
                      selected: p.key == _paper,
                      lockShown: !allowed('paper.${p.key.key}'),
                      locked: !allowed('paper.${p.key.key}'),
                      onPressed: () {
                        if (!allowOrUpgrade(context, ref, 'paper.${p.key.key}')) return;
                        setState(() => _paper = p.key);
                      },
                    ),
                ]),
                const SizedBox(height: 8),
                Text(sizeNote(_format, _pageCount, _paper), style: zmNote),
                const SizedBox(height: 22),
                const Text('Background', style: zmH2),
                const SizedBox(height: 12),
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final pt in background.patterns.values)
                    ZmChip(
                      label: pt.label,
                      leading: PatternSwatch(pt.key, selected: pt.key == _background),
                      selected: pt.key == _background,
                      lockShown: pt.feature != null && !allowed(pt.feature!),
                      locked: pt.feature != null && !allowed(pt.feature!),
                      onPressed: () {
                        if (pt.feature != null && !allowOrUpgrade(context, ref, pt.feature!)) return;
                        setState(() => _background = pt.key);
                      },
                    ),
                ]),
                const SizedBox(height: 8),
                const Text('Prints faintly behind your pages. You can change it per page later.', style: zmNote),
                const SizedBox(height: 22),
                const Text('Title', style: zmH2),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('new-title'),
                  controller: _name,
                  maxLength: textLimits.title,
                  style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 16, color: Zm.ink),
                  decoration: zmFieldDecoration(hint: 'Untitled zine', onDesk: true),
                ),
                const SizedBox(height: 8),
                const Text('Printed on the cover. You can change it later.', style: zmNote),
              ]),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x004E4C64), Color(0x8C4E4C64)],
                ),
              ),
              child: TourTarget(id: 'create', child: ZmButton(
                key: const Key('create'),
                label: _format == ZineFormat.mini ? 'Create mini-zine' : 'Create $_pageCount-page booklet',
                icon: 'plus',
                kind: ZmButtonKind.onDesk,
                wide: true,
                onPressed: _creating ? null : _create,
              )),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _formatCard(ZineFormat f, String title, String text, String svg) {
    final on = _format == f;
    return Semantics(
      button: true,
      selected: on,
      label: '$title. $text',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => setState(() {
          _format = f;
          if (f == ZineFormat.mini) _pageCount = 8;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Zm.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? Zm.ink : Colors.transparent, width: 2),
            boxShadow: const [BoxShadow(color: Color(0x2E1C1932), blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: Stack(children: [
            Row(children: [
              Container(
                width: 120,
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: Zm.surface2, borderRadius: BorderRadius.circular(12)),
                child: AspectRatio(aspectRatio: 132 / 80, child: SvgPicture.string(svg)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(title, style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 17, color: Zm.ink)),
                    const ZmTag('Free'),
                  ]),
                  const SizedBox(height: 4),
                  Text(text, style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 14, color: Zm.ink2, height: 1.4)),
                ]),
              ),
            ]),
            if (on)
              Positioned(
                top: 0,
                right: 0,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(color: Zm.ink, shape: BoxShape.circle),
                  child: const Center(child: ZmIcon('check', size: 16, color: Colors.white)),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _soonCard(String kind, String label) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 5),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x4DFFFFFF), width: 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Opacity(opacity: 0.55, child: AspectRatio(aspectRatio: 132 / 80, child: SvgPicture.string(soonDiagram(kind)))),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: Zm.onBg2)),
          const SizedBox(height: 4),
          const ZmTag('Soon', soon: true),
        ]),
      );
}
