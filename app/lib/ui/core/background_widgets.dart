// Page backgrounds (paper styles): pattern swatches and the zine-wide controls
// (the demo's ui/background.js).

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../editor/view_models/editor_controller.dart';
import 'app_providers.dart';
import 'app_sheets.dart';
import 'theme.dart';
import 'zm_icons.dart';
import 'zm_widgets.dart';

/// A small square that looks like the pattern, for chips.
class PatternSwatch extends StatelessWidget {
  const PatternSwatch(this.pattern, {super.key, this.selected = false});
  final PatternKey pattern;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 20,
    height: 20,
    decoration: BoxDecoration(
      color: const Color(0xFFFBFAF6),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: selected ? Zm.line : Zm.glassLine),
    ),
    child: CustomPaint(painter: _SwatchPainter(pattern)),
  );
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.pattern);
  final PatternKey pattern;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF8F8D9C)
      ..strokeWidth = 1;
    const s = 5.0;
    if (pattern == PatternKey.squares) {
      for (var x = s; x < size.width; x += s) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
      }
      for (var y = s; y < size.height; y += s) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      }
    } else if (pattern == PatternKey.dots) {
      for (var x = s; x < size.width; x += s) {
        for (var y = s; y < size.height; y += s) {
          canvas.drawCircle(Offset(x, y), 1, p);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SwatchPainter old) => old.pattern != pattern;
}

const _patternIcon = {PatternKey.none: 'blank', PatternKey.squares: 'grid', PatternKey.dots: 'dots'};

List<SegOption<PatternKey>> patternOptions(LibraryState? lib, {bool icons = true}) => [
  for (final p in background.patterns.values)
    SegOption(
      p.key,
      p.label,
      icon: icons ? _patternIcon[p.key] : null,
      locked: p.feature != null && !(lib?.isAllowed(p.feature!) ?? false),
    ),
];

/// The zine-wide background controls, a dropdown in the editor panel so the
/// page stays in view while they are adjusted (#38). Changes apply live.
class ZineBackgroundSection extends ConsumerStatefulWidget {
  const ZineBackgroundSection({super.key, required this.controller});

  final EditorController controller;

  @override
  ConsumerState<ZineBackgroundSection> createState() => _ZineBackgroundSectionState();
}

class _ZineBackgroundSectionState extends ConsumerState<ZineBackgroundSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: LinkButton(
            key: const Key('zine-background'),
            label: _open ? 'Hide zine background' : 'Zine background and fine-tune',
            onPressed: () => setState(() => _open = !_open),
          ),
        ),
        if (_open) _controls(context, c),
      ],
    );
  }

  Widget _controls(BuildContext ctx, EditorController c) {
    final lib = ref.watch(libraryProvider).value;
    final bg = zineBackground(c.zine);
    final fineLocked =
        !((lib?.isAllowed('background.spacing') ?? false) &&
            (lib?.isAllowed('background.color') ?? false) &&
            (lib?.isAllowed('background.opacity') ?? false));
    void set(BackgroundSettings next) => c.setZineBackground(next);
    final hasOverrides = c.zine.pages.any((p) => p.background != PageBackground.inherit);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('All pages', style: zmLabel),
        const SizedBox(height: 6),
        Segmented<PatternKey>(
          label: 'Background for all pages',
          options: patternOptions(lib),
          value: bg.pattern,
          onChanged: (v) {
            final f = background.patterns[v]!.feature;
            if (f != null && !allowOrUpgrade(ctx, ref, f)) return;
            set(bg.copyWith(pattern: v));
          },
        ),
        const SizedBox(height: 6),
        const Text('Any page can still pick its own background in the editor.', style: zmNoteInk),
        if (hasOverrides) LinkButton(label: 'Set every page back to this default', onPressed: c.resetPageBackgrounds),
        const SizedBox(height: 16),
        const Text('Around photos in Fit mode', style: zmLabel),
        const SizedBox(height: 6),
        Segmented<PhotoMat>(
          options: const [SegOption(PhotoMat.grid, 'Grid shows'), SegOption(PhotoMat.plain, 'Plain border')],
          value: bg.photoMat,
          onChanged: (v) => set(bg.copyWith(photoMat: v)),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(child: Text('Fine-tune', style: zmItemTitle)),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: Zm.surface2, borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ZmIcon(fineLocked ? 'lock' : 'sparkle', size: 14, color: Zm.ink),
                            const SizedBox(width: 4),
                            const Text('Pro', style: zmLabel),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (fineLocked)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        'Free zines print a 5 mm grid in light grey. Pro lets you change the spacing, ink colour and strength.',
                        style: zmNoteInk,
                      ),
                    ),
                  Opacity(
                    opacity: fineLocked ? 0.45 : 1,
                    child: AbsorbPointer(
                      absorbing: fineLocked,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 10),
                          const Text('Spacing', style: zmLabel),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final mm in background.spacingOptionsMm)
                                ZmChip(
                                  label: '${mm.round()} mm',
                                  selected: mm == bg.spacingMm,
                                  onLight: true,
                                  onPressed: () => set(bg.copyWith(spacingMm: mm)),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          const Text('Ink colour', style: zmLabel),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 10,
                            children: [
                              for (final e in background.colors.entries)
                                Semantics(
                                  button: true,
                                  selected: e.key == bg.color,
                                  label: e.value.label,
                                  excludeSemantics: true,
                                  child: GestureDetector(
                                    onTap: () => set(bg.copyWith(color: e.key)),
                                    child: Container(
                                      width: 40,
                                      height: 40,
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(color: e.key == bg.color ? Zm.ink : Colors.transparent, width: 2),
                                      ),
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Color(int.parse('FF${e.value.hex.substring(1)}', radix: 16)),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          LabeledSlider(
                            label: 'Strength',
                            value: bg.opacity * 100,
                            min: background.opacityMin * 100,
                            max: background.opacityMax * 100,
                            step: 5,
                            format: (v) => '${v.round()}%',
                            onChanged: (v) => set(bg.copyWith(opacity: v / 100)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              if (fineLocked)
                Positioned.fill(
                  child: Semantics(
                    button: true,
                    label: 'Spacing, ink colour and strength are Pro features. See what’s in Pro',
                    child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => openUpgrade(ctx, ref)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String zineBackgroundSummary(Zine z) => backgroundSummary(zineBackground(z));
