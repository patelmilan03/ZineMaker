// The stickers to put on a page: tape, stamps, shapes and letters.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../domain/core/decor.dart';
import '../../../platform/render/decor.dart' show drawSticker;
import '../../core/zm_widgets.dart';

class StickerPicker extends StatefulWidget {
  const StickerPicker({super.key, required this.onPick});

  final ValueChanged<String> onPick;

  @override
  State<StickerPicker> createState() => _StickerPickerState();
}

class _StickerPickerState extends State<StickerPicker> {
  StickerGroup _group = StickerGroup.tape;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Segmented<StickerGroup>(
          key: const Key('sticker-group'),
          label: 'Kind of sticker',
          options: [for (final g in StickerGroup.values) SegOption(g, g.label)],
          value: _group,
          onChanged: (g) => setState(() => _group = g),
        ),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: _group == StickerGroup.letters ? 6 : 3,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: _group == StickerGroup.letters ? 0.95 : 1.6,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: [for (final kind in stickerKinds[_group]!) _choice(kind)],
        ),
      ]);

  Widget _choice(String kind) => Semantics(
        button: true,
        label: 'Add ${stickerName(kind)}',
        excludeSemantics: true,
        onTap: () => widget.onPick(kind),
        child: DecoratedBox(
          decoration: optionBox(false),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              key: Key('sticker-$kind'),
              onTap: () => widget.onPick(kind),
              child: CustomPaint(painter: _StickerPainter(kind), child: const SizedBox.expand()),
            ),
          ),
        ),
      );
}

/// A sticker as large as fits, with lines as thick as on the page.
class _StickerPainter extends CustomPainter {
  const _StickerPainter(this.kind);
  final String kind;

  @override
  void paint(Canvas canvas, Size size) {
    final s = newSticker(kind, '', 0, 1);
    final room = Size(size.width - 20, size.height - 16);
    final w = math.min(room.width, room.height * s.w / s.h);
    final h = w * s.h / s.w;
    final page = math.max(w, h) * 2.4;
    canvas.translate((size.width - page) / 2, (size.height - page) / 2);
    drawSticker(
      canvas,
      Sticker(id: '', kind: kind, x: (1 - w / page) / 2, y: (1 - h / page) / 2, w: w / page, h: h / page, rotation: s.rotation),
      page,
      page,
      1,
    );
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.kind != kind;
}
