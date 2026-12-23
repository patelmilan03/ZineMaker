// Look: the nine mats, and day or night. Changes the app only.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_providers.dart';
import '../../core/palette.dart';
import '../../core/theme.dart';
import '../../core/theme_controller.dart';
import '../../core/zm_widgets.dart';

class LookScreen extends ConsumerWidget {
  const LookScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(appServicesProvider).repo;
    return ZmPaperScreen(title: 'Look', children: [
      Text('Changes the app only. Your zines stay the same.', style: zmNoteInk),
      const SizedBox(height: 14),
      ThemePicker(onPick: (p) => setTheme(repo, p)),
      const SizedBox(height: 26),
      Text('Day and night', style: zmH2),
      const SizedBox(height: 10),
      Segmented<ZmMode>(
        key: const Key('mode'),
        label: 'Day and night',
        options: [for (final m in ZmMode.values) SegOption(m, m.label)],
        value: zmMode,
        onChanged: (m) => setMode(repo, m),
      ),
      const SizedBox(height: 10),
      Text('At night the mat, menus and tools go dark. Your pages stay white. Dark is always dark.', style: zmNoteInk),
    ]);
  }
}

/// The looks as tiles: a piece of the mat with its paper and colours on it.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.onPick});

  final void Function(ZmPalette) onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const gap = 10.0;
        final perRow = c.maxWidth >= 560 ? 4 : c.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 330 ? 3 : 2;
        final w = ((c.maxWidth - gap * (perRow - 1)) / perRow).floorToDouble();
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final p in zmPalettes)
            SizedBox(width: w, child: _ThemeTile(palette: p, selected: p.id == Zm.palette.id, onTap: () => onPick(p))),
        ]);
      });
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({required this.palette, required this.selected, required this.onTap});

  final ZmPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        label: '${palette.name}${selected ? ', in use' : ''}',
        onTap: onTap,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            key: ValueKey('theme-${palette.id}'),
            decoration: optionBox(selected),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Container(
                height: 78,
                color: palette.day.mat,
                child: CustomPaint(
                  painter: MatPainter(palette.day.onMat, step: 13),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      for (final (i, c) in palette.swatch.skip(1).indexed) ...[
                        if (i > 0) const SizedBox(width: 4),
                        Expanded(child: Container(height: 38, color: c)),
                      ],
                    ]),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(palette.name, style: zmLabel.copyWith(fontSize: 16)),
                  Text(selected ? 'In use' : 'Tap to use', style: zmNoteInk.copyWith(fontSize: 14)),
                ]),
              ),
            ]),
          ),
        ),
      );
}
