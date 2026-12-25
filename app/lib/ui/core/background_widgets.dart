// Page backgrounds (paper styles): the zine-wide controls.

import 'package:flutter/material.dart';

import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../editor/view_models/editor_controller.dart';
import 'theme.dart';
import 'zm_widgets.dart';

const _patternIcon = {PatternKey.none: 'blank', PatternKey.squares: 'grid', PatternKey.dots: 'dots'};

/// The zine-wide background controls. Changes show on the page at once.
class ZineBackgroundSection extends StatelessWidget {
  const ZineBackgroundSection({super.key, required this.controller});

  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final bg = zineBackground(c.zine);
    void set(BackgroundSettings next) => c.setZineBackground(next);
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(t, style: zmLabel));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<PatternKey>(
        label: 'Background for all pages',
        options: [for (final p in background.patterns.values) SegOption(p.key, p.label, icon: _patternIcon[p.key])],
        value: bg.pattern,
        onChanged: (v) => set(bg.copyWith(pattern: v)),
      ),
      if (hasPageOverrides(c.zine))
        Align(alignment: Alignment.centerLeft, child: LinkButton(label: 'Set every page back to this', onPressed: c.resetPageBackgrounds)),
      if (bg.pattern == PatternKey.none)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text('Squares and dots print faintly behind your pages.', style: zmNoteInk))
      else ...[
        label('Ink'),
        Wrap(spacing: 4, children: [
          for (final e in background.colors.entries)
            Semantics(
              button: true,
              selected: e.key == bg.color,
              label: e.value.label,
              excludeSemantics: true,
              onTap: () => set(bg.copyWith(color: e.key)),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => set(bg.copyWith(color: e.key)),
                child: Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: e.key == bg.color ? Zm.border : Colors.transparent, width: 3)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(shape: BoxShape.circle, color: Color(int.parse('FF${e.value.hex.substring(1)}', radix: 16))),
                  ),
                ),
              ),
            ),
        ]),
        label('Spacing'),
        Segmented<double>(
          label: 'Spacing',
          options: [for (final mm in background.spacingOptionsMm) SegOption(mm, '${mm.round()} mm')],
          value: bg.spacingMm,
          onChanged: (mm) => set(bg.copyWith(spacingMm: mm)),
        ),
        const SizedBox(height: 14),
        LabeledSlider(
          label: 'Strength',
          value: bg.opacity * 100,
          min: background.opacityMin * 100,
          max: background.opacityMax * 100,
          step: 5,
          format: (v) => '${v.round()}%',
          onChanged: (v) => set(bg.copyWith(opacity: v / 100)),
        ),
        label('Around photos that show all of themselves'),
        Segmented<PhotoMat>(
          label: 'Around photos',
          options: const [SegOption(PhotoMat.grid, 'Background shows'), SegOption(PhotoMat.plain, 'Plain border')],
          value: bg.photoMat,
          onChanged: (v) => set(bg.copyWith(photoMat: v)),
        ),
      ],
    ]);
  }
}

String zineBackgroundSummary(Zine z) => backgroundSummary(zineBackground(z));
