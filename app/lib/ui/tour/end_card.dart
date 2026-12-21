// Shown when the tour ends: a short welcome and where to go next.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../core/zm_widgets.dart';

void showTourEndCard(BuildContext context) {
  showZmSheet<void>(
    context,
    title: 'That’s a zine',
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ZineMaker is free: make as many zines as you like and export as often as you want.',
            style: zmNoteInk,
          ),
          const SizedBox(height: 14),
          ZmButton(
            key: const Key('tour-done'),
            label: 'Start making',
            wide: true,
            onPressed: () => Navigator.pop(ctx),
          ),
        ],
      ),
    ),
  );
}
