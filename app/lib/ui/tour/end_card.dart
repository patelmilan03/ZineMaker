// Shown when the tour ends: what free includes, what Pro adds, the one-zine
// rule and where to get Pro. Add to the lists as features arrive; [soon]
// marks what isn't built yet.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/core/config.dart';
import '../core/app_sheets.dart';
import '../core/theme.dart';
import '../core/zm_widgets.dart';

typedef _Line = ({String text, bool soon});

const List<_Line> _free = [
  (text: 'Edit the 3 sample zines (their layout stays)', soon: false),
  (text: '$freeZineLimit zine of your own', soon: false),
  (text: '$freeExportsPerMonth PDF exports a month', soon: false),
  (text: '3 built-in layouts plus 1 custom layout', soon: true),
];

const List<_Line> _pro = [
  (text: 'Unlimited zines and exports', soon: false),
  (text: '12, 16 and 20 page booklets', soon: false),
  (text: 'A3 and A5 paper', soon: false),
  (text: 'Pro fonts', soon: false),
  (text: 'Dot grid and paper controls', soon: false),
  (text: 'More layouts and free-form layout', soon: true),
  (text: 'Saved templates, synced across devices', soon: true),
  (text: 'No ads', soon: true),
];

void showTourEndCard(BuildContext context) {
  Widget list(String title, List<_Line> lines) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: zmItemTitle),
      const SizedBox(height: 4),
      for (final l in lines)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: zmItemSub),
              Expanded(child: Text(l.text, style: zmItemSub)),
              if (l.soon) const ZmTag('Soon', soon: true),
            ],
          ),
        ),
      const SizedBox(height: 14),
    ],
  );
  showZmSheet<void>(
    context,
    title: 'That’s a zine',
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          list('Free', _free),
          list('Pro', _pro),
          const Text(
            'Your own zine uses your one free slot, and deleting it doesn’t give the slot back.',
            style: zmNoteInk,
          ),
          const SizedBox(height: 6),
          const Text(
            'Get Pro any time: Menu, then What’s in Pro. Buying is coming soon.',
            style: zmNoteInk,
          ),
          const SizedBox(height: 14),
          ZmButton(
            key: const Key('tour-done'),
            label: 'Start making',
            wide: true,
            onPressed: () => Navigator.pop(ctx),
          ),
          const SizedBox(height: 10),
          ZmButton(
            label: 'See Pro',
            kind: ZmButtonKind.secondary,
            wide: true,
            onPressed: () => openUpgrade(ctx, ref),
          ),
        ],
      ),
    ),
  );
}
