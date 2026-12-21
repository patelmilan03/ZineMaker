// Sheets shared by several screens (the demo's app.js): menu, Pro upgrade,
// a zine's More sheet, library actions and fold help.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../data/services/pro_service.dart';
import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../../domain/core/pro_key.dart';
import '../../domain/core/model.dart' as core show changeFormat;
import '../../routing/routes.dart';
import '../fold/diagrams.dart';
import '../tour/tour.dart';
import 'app_providers.dart';
import 'palette.dart';
import 'theme.dart';
import 'theme_controller.dart';
import 'zm_icons.dart';
import 'zm_widgets.dart';

String formatLabelOf(Zine z) => formatLabel(z.format, z.paper);

void openMenu(BuildContext context, WidgetRef ref, {void Function(String focusId)? onSamplesAdded}) {
  showZmSheet<void>(
    context,
    title: 'Menu',
    builder: (ctx) => Consumer(builder: (ctx, ref, _) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('THEME', style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 0.8, color: Zm.text2)),
        const SizedBox(height: 8),
        ThemePicker(onPick: (p) => setTheme(ref.read(appServicesProvider).repo, p)),
        const SizedBox(height: 4),
        Text('Changes the whole app straight away. Your zines keep their own cover colours.', style: zmNoteInk),
        const SizedBox(height: 12),
        ListItem(
          icon: 'book',
          title: 'Replay the tour',
          sub: 'Make a zine, step by step',
          onTap: () {
            Navigator.pop(ctx);
            Tour.instance.start();
          },
        ),
        ListItem(
          icon: 'copy',
          title: 'Add the sample zines again',
          sub: 'Three examples to explore',
          onTap: () async {
            Navigator.pop(ctx);
            toast(context, 'Adding samples…');
            final made = await ref.read(libraryProvider.notifier).addSamples();
            if (made.isNotEmpty) {
              onSamplesAdded?.call(made.last.id);
            } else if (context.mounted) {
              toast(context, 'All three samples are already here');
            }
          },
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Zm.surface2, borderRadius: BorderRadius.circular(16)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ZmIcon('shield', size: 20, color: Zm.ink),
            SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Private by design', style: zmItemTitle),
                Text(
                  'Your zines and photos are stored on this device only. Nothing is uploaded, and PDFs are made on this device.',
                  style: zmItemSub,
                ),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('${app.name} · ${app.version}', textAlign: TextAlign.center, style: zmNoteInk),
      ]);
    }),
  );
}

/// "Enter a Pro key": a friend key unlocks Pro on up to two devices.
Future<void> openRedeem(BuildContext context, WidgetRef ref) async {
  final outcome = await showDialog<Redeemed>(context: context, builder: (ctx) => const _RedeemDialog());
  if (outcome != null && context.mounted) {
    toast(context, 'Pro unlocked (${outcome.devicesUsed} of ${outcome.maxDevices} devices used on this key)');
  }
}

class _RedeemDialog extends ConsumerStatefulWidget {
  const _RedeemDialog();
  @override
  ConsumerState<_RedeemDialog> createState() => _RedeemDialogState();
}

class _RedeemDialogState extends ConsumerState<_RedeemDialog> {
  final _controller = TextEditingController();
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final key = _controller.text.trim();
    if (key.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _message = 'Checking…';
    });
    final r = await ref.read(libraryProvider.notifier).redeemKey(key);
    if (!mounted) return;
    switch (r) {
      case Redeemed():
        Navigator.pop(context, r);
      case RedeemFailed(:final message):
        setState(() {
          _busy = false;
          _message = message;
        });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Zm.surface,
        title: Text('Enter a Pro key', style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, color: Zm.ink)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Got a Pro key from a friend? Enter it here. One key works on two devices.', style: zmItemSub),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('pro-key-field'),
            controller: _controller,
            autofocus: true,
            maxLength: 40,
            enabled: !_busy,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            // Hyphens go in as the key is typed; pastes are reformatted.
            inputFormatters: [
              TextInputFormatter.withFunction((old, next) {
                final v = formatProKey(next.text);
                return TextEditingValue(text: v, selection: TextSelection.collapsed(offset: v.length));
              }),
            ],
            onSubmitted: (_) => _submit(),
            style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, color: Zm.ink),
            decoration: zmFieldDecoration(label: 'Pro key', hint: 'ZM-XXXX-XXXX-XXXX-XXXX'),
          ),
          if (_message != null) Text(_message!, style: zmNoteInk),
        ]),
        actions: [
          ZmButton(label: 'Cancel', kind: ZmButtonKind.secondary, small: true, onPressed: () => Navigator.pop(context)),
          ZmButton(label: 'Unlock Pro', small: true, onPressed: _busy ? null : _submit),
        ],
      );
}

/// The New buttons.
void openNewZine(BuildContext context, WidgetRef ref) => openNew(context);

Future<void> deleteZineFlow(BuildContext context, WidgetRef ref, Zine zine) async {
  final ok = await confirmDialog(
    context,
    title: 'Delete “${zine.name}”?',
    message: 'This removes the zine and its photos from this device. It can’t be undone.',
    confirmLabel: 'Delete',
    danger: true,
  );
  if (!ok) return;
  await ref.read(libraryProvider.notifier).delete(zine.id);
  if (context.mounted) toast(context, 'Zine deleted');
}

Future<String?> duplicateFlow(BuildContext context, WidgetRef ref, Zine zine) async {
  final copy = await ref.read(libraryProvider.notifier).duplicate(zine);
  if (context.mounted) toast(context, 'Duplicated');
  return copy.id;
}

Future<void> renameFlow(BuildContext context, WidgetRef ref, Zine zine) async {
  final v = await promptDialog(context, title: 'Rename zine', label: 'Name in your library', value: zine.name, maxLength: textLimits.name);
  if (v == null) return;
  await ref.read(libraryProvider.notifier).rename(zine, v);
}

void openMore(BuildContext context, WidgetRef ref, Zine zine, {void Function(String id)? onFocus}) {
  showZmSheet<void>(
    context,
    title: zine.name,
    builder: (ctx) {
      void go(VoidCallback f) {
        Navigator.pop(ctx);
        f();
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListItem(icon: 'edit', title: 'Edit pages', sub: formatLabelOf(zine), onTap: () => go(() => openEditor(context, zine.id))),
        ListItem(icon: 'book', title: 'Preview in 3D', onTap: () => go(() => openPreview(context, zine.id))),
        ListItem(icon: 'rename', title: 'Rename', onTap: () => go(() => renameFlow(context, ref, zine))),
        ListItem(
          icon: 'pages',
          title: 'Change format',
          sub: '${zine.format == ZineFormat.mini ? 'Mini-zine' : 'Booklet'} · ${zine.pageCount} pages',
          onTap: () => go(() async {
            final choice = await pickFormat(context, ref, zine);
            if (choice != null) await ref.read(libraryProvider.notifier).changeFormat(zine, choice.format, choice.pageCount);
          }),
        ),
        ListItem(
          icon: 'copy',
          title: 'Duplicate',
          sub: 'Copies pages and photos',
          onTap: () => go(() async {
            final id = await duplicateFlow(context, ref, zine);
            if (id != null) onFocus?.call(id);
          }),
        ),
        ListItem(
          icon: 'fold',
          title: 'How to fold',
          sub: zine.format == ZineFormat.mini ? 'Step by step in 3D' : null,
          onTap: () => go(() => openFoldHelp(context, zine)),
        ),
      ]);
    },
  );
}

/// Mini-zines get the 3D walkthrough; booklets get pictures (D4c).
void openFoldHelp(BuildContext context, Zine zine) {
  if (zine.format == ZineFormat.mini) {
    openFoldTutorial(context, zine.id);
  } else {
    openFoldSteps(context, mini: false);
  }
}

void openFoldSteps(BuildContext context, {required bool mini, String? note}) {
  final steps = foldSteps(mini: mini);
  showZmSheet<void>(
    context,
    title: mini ? 'How to fold a mini-zine' : 'How to fold a booklet',
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(note, style: zmNoteInk)),
      for (var i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              decoration: BoxDecoration(color: Zm.surface2, borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.all(8),
              child: AspectRatio(aspectRatio: 1.6, child: SvgPicture.string(steps[i].svg)),
            ),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(color: Zm.ink, shape: BoxShape.circle),
                child: Center(
                  child: Text('${i + 1}', style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(steps[i].title, style: zmItemTitle),
                  Text(steps[i].text, style: zmItemSub),
                ]),
              ),
            ]),
          ]),
        ),
    ]),
  );
}

/// Asks for a new format and page count for [zine]. When some pages with
/// content would not fit, names them and asks to confirm. Returns null when
/// cancelled or unchanged.
Future<({ZineFormat format, int pageCount})?> pickFormat(BuildContext context, WidgetRef ref, Zine zine) async {
  var format = zine.format;
  var pages = zine.pageCount;
  final picked = await showZmSheet<({ZineFormat format, int pageCount})>(
    context,
    title: 'Change format',
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        Widget card(ZineFormat f, String title, String text) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ListItem(
                icon: f == format ? 'check' : (f == ZineFormat.mini ? 'fold' : 'book'),
                title: title,
                sub: text,
                onTap: () => setState(() {
                  format = f;
                  if (f == ZineFormat.mini) pages = 8;
                }),
              ),
            );
        final changed = format != zine.format || pages != zine.pageCount;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          card(ZineFormat.mini, 'Mini-zine', 'One sheet, 8 small pages. Fold it, make one cut, no staples.'),
          card(ZineFormat.booklet, 'Stapled booklet', 'Sheets folded in half and stapled on the fold. Pages come in fours.'),
          if (format == ZineFormat.booklet) ...[
            Text('Pages', style: zmLabel),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in formats[ZineFormat.booklet]!.pageCounts)
                ZmChip(
                  label: '$n pages',
                  selected: n == pages,
                  onLight: true,
                  lockShown: isProFeature('pages.$n'),
                  locked: false,
                  onPressed: () {
                    setState(() => pages = n);
                  },
                ),
            ]),
          ],
          const SizedBox(height: 10),
          Text('The cover and back cover stay. Inner pages keep their order; extra pages are added blank before the back cover.',
              style: zmNoteInk),
          const SizedBox(height: 14),
          ZmButton(
            key: const Key('apply-format'),
            label: 'Change format',
            wide: true,
            onPressed: changed ? () => Navigator.pop(ctx, (format: format, pageCount: pages)) : null,
          ),
        ]);
      },
    ),
  );
  if (picked == null || !context.mounted) return null;
  final lost = core.changeFormat(zine, picked.format, picked.pageCount).lostPages;
  if (lost.isNotEmpty) {
    final list = lost.length == 1 ? 'Page ${lost.first}' : 'Pages ${lost.sublist(0, lost.length - 1).join(', ')} and ${lost.last}';
    final ok = await confirmDialog(
      context,
      title: 'Some pages won’t fit',
      message: '$list ${lost.length == 1 ? 'has' : 'have'} content and will be removed.',
      confirmLabel: 'Remove and change',
      danger: true,
    );
    if (!ok) return null;
  }
  return picked;
}

/// The eight themes as tiles: four dots (paper, primary, secondary, accent)
/// and the name. The one in use gets the primary colour and a hard shadow.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key, required this.onPick});

  final void Function(ZmPalette) onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        const gap = 10.0;
        final w = (c.maxWidth - gap) / 2;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final p in zmPalettes)
            SizedBox(
              width: w,
              child: _ThemeTile(palette: p, selected: p.id == Zm.palette.id, onTap: () => onPick(p)),
            ),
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
        label: '${palette.name} theme${selected ? ', in use' : ''}',
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            key: ValueKey('theme-${palette.id}'),
            constraints: const BoxConstraints(minHeight: 88),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selected ? Zm.action : Zm.raised,
              borderRadius: BorderRadius.circular(Zm.radius),
              border: Border.all(color: Zm.border, width: Zm.borderWidth),
              boxShadow: selected ? Zm.shadowMd : null,
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                for (final c in palette.swatch)
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.only(right: 6),
                    decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Zm.border, width: 2)),
                  ),
              ]),
              const SizedBox(height: 10),
              Text(palette.name,
                  style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: selected ? Zm.onAction : Zm.text)),
              Text(selected ? 'In use' : 'Tap to switch',
                  style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 11, color: selected ? Zm.onAction : Zm.text2)),
            ]),
          ),
        ),
      );
}
