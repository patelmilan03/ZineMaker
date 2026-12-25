// Sheets shared by several screens: menu, privacy, about, a zine's More
// sheet, library actions and fold help.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/services/posthog_setup.dart';
import '../../data/services/pro_service.dart';
import '../../data/services/whats_new.dart';
import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../../domain/core/pro_key.dart';
import '../../domain/core/model.dart' as core show changeFormat;
import '../../routing/routes.dart';
import '../../version.dart';
import '../account/widgets/account_sheets.dart';
import '../fold/diagrams.dart';
import 'app_providers.dart';
import 'theme.dart';
import 'tips.dart';
import 'zm_icons.dart';
import 'zm_widgets.dart';

String formatLabelOf(Zine z) => formatLabel(z.format, z.paper);

Future<void> _openSite(String page) =>
    launchUrl(Uri.parse('https://zinemaker-3q0.pages.dev/$page'), mode: LaunchMode.externalApplication);

void openMenu(BuildContext context, WidgetRef ref, {void Function(String focusId)? onSamplesAdded}) {
  final library = ref.read(libraryProvider);
  showZmSheet<void>(
    context,
    title: app.name,
    builder: (ctx) {
      void go(VoidCallback f) {
        Navigator.pop(ctx);
        f();
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListItem(icon: 'drop', title: 'Look', note: Zm.palette.name, onTap: () => go(() => openLook(context))),
        // Sign-in is hidden while the app is free. Someone who is still signed
        // in from before keeps their way out.
        if (library.value?.accountEmail != null)
          ListItem(icon: 'user', title: 'Account', note: 'Signed in', onTap: () => go(() => openAccount(context, ref))),
        ListItem(
          icon: 'info',
          title: 'Replay the tips',
          sub: 'Each screen shows its short tip once more when you open it.',
          onTap: () => go(() => showTipsAgain(ref.read(appServicesProvider).repo)),
        ),
        ListItem(
          icon: 'undo',
          title: 'Bring back the samples',
          onTap: () => go(() async {
            final made = await ref.read(libraryProvider.notifier).addSamples();
            if (made.isNotEmpty) onSamplesAdded?.call(made.last.id);
            if (!context.mounted) return;
            toast(
                context,
                made.isEmpty
                    ? 'All three samples are already on your mat.'
                    : made.length == 1
                        ? 'One sample is back.'
                        : '${made.length} samples are back.');
          }),
        ),
        ListItem(
          icon: 'fold',
          title: 'Practise folding',
          onTap: () => go(() {
            final mini = library.value?.zines.where((z) => z.format == ZineFormat.mini).firstOrNull;
            mini == null ? openFoldSteps(context, mini: true) : openFoldHelp(context, mini);
          }),
        ),
        ListItem(icon: 'lock', title: 'Privacy', onTap: () => go(() => openPrivacy(context, ref))),
        ListItem(icon: 'sparkle', title: 'What’s new', onTap: () => go(() => openWhatsNew(context))),
        ListItem(icon: 'book', title: 'About', note: 'Version $appVersion', onTap: () => go(() => openAbout(context))),
      ]);
    },
  );
}

void openPrivacy(BuildContext context, WidgetRef ref) => showZmSheet<void>(
      context,
      title: 'Privacy',
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final line in const [
          'Your zines and photos are kept on this phone. We hold no copy of them.',
          'If your phone’s own backup is on, Android may include them in the backup in your Google account.',
          'You don’t need an account, and there are no ads. Making, printing and folding work in flight mode.',
          'A file only leaves the phone when you print, save or share it.',
          'Deleting the app deletes your zines, so save the ones you want to keep.',
        ])
          Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(line)),
        if (usageStatsAvailable) _UsageStatsSwitch(onChanged: (on) => setUsageStatsAllowed(ref.read(appServicesProvider).repo, on)),
        Wrap(spacing: 16, children: [
          LinkButton(label: 'Privacy policy', color: Zm.ink, onPressed: () => _openSite('privacy')),
          LinkButton(label: 'Terms of use', color: Zm.ink, onPressed: () => _openSite('terms')),
        ]),
      ]),
    );

/// "Allow usage statistics": on until the person turns it off.
class _UsageStatsSwitch extends StatelessWidget {
  const _UsageStatsSwitch({required this.onChanged});
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: usageStatsAllowed,
        builder: (context, on, _) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SwitchListTile(
            key: const Key('usage-stats'),
            contentPadding: EdgeInsets.zero,
            title: Text('Allow usage statistics', style: zmLabel),
            subtitle: Text(
              'Sends which screens you open and what you make, plus error reports. These can quote words from a zine, but never hold your photos.',
              style: zmNoteInk,
            ),
            thumbColor: WidgetStatePropertyAll(on ? Zm.onAction : Zm.text2),
            trackColor: WidgetStatePropertyAll(on ? Zm.action : Zm.sunken),
            trackOutlineColor: WidgetStatePropertyAll(on ? Zm.action : Zm.text2),
            value: on,
            onChanged: onChanged,
          ),
        ),
      );
}

/// Opens by itself once after an update, with only what is new to this person,
/// or from the menu with everything.
Future<void> openWhatsNew(BuildContext context, [List<Release> news = releases]) => showZmSheet<void>(
      context,
      title: 'What’s new',
      builder: (ctx) => Column(key: const Key('whats-new'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in news) ...[
          Text(r.date, style: zmNoteInk),
          const SizedBox(height: 4),
          for (final n in r.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ZmIcon(n.icon, size: 24, color: Zm.text),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n.title, style: zmItemTitle),
                    Text(n.text, style: zmItemSub),
                  ]),
                ),
              ]),
            ),
          const SizedBox(height: 12),
        ],
        ZmButton(key: const Key('whats-new-ok'), label: 'Got it', wide: true, onPressed: () => Navigator.pop(ctx)),
      ]),
    );

void openAbout(BuildContext context) => showZmSheet<void>(
      context,
      title: 'About',
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('AmaaZine turns your photos into a zine you print on ordinary paper, fold and give away.'),
        const SizedBox(height: 10),
        Text('Version $appVersion', style: zmNoteInk),
        const SizedBox(height: 10),
        ListItem(
          icon: 'paper',
          title: 'Open source licences',
          onTap: () {
            Navigator.pop(ctx);
            showLicensePage(context: context, applicationName: app.name, applicationVersion: appVersion);
          },
        ),
      ]),
    );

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
        title: Text('Enter a Pro key', style: zmH1),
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
            style: zmField,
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

Future<bool> deleteZineFlow(BuildContext context, WidgetRef ref, Zine zine) async {
  final ok = await confirmDialog(
    context,
    title: 'Delete ${zine.name}?',
    message: 'The zine and its photos go from this phone. There is no other copy.',
    cancelLabel: 'Keep it',
    confirmLabel: 'Delete',
    danger: true,
  );
  if (!ok) return false;
  await ref.read(libraryProvider.notifier).delete(zine.id);
  if (context.mounted) toast(context, 'Deleted ${zine.name}.');
  return true;
}

Future<void> renameFlow(BuildContext context, WidgetRef ref, Zine zine) async {
  final v = await promptDialog(context, title: 'Rename zine', label: 'Name', value: zine.name, maxLength: textLimits.name, confirmLabel: 'Rename');
  if (v == null) return;
  await ref.read(libraryProvider.notifier).rename(zine, v);
}

String zineSummary(Zine z) => '${z.format == ZineFormat.mini ? 'Mini-zine' : 'Stapled booklet'}, ${z.pageCount} pages';

/// Everything one zine can do. [preview] is off where it is already open.
void openMore(BuildContext context, WidgetRef ref, Zine zine, {void Function(String id)? onFocus, bool preview = true, VoidCallback? onDeleted}) {
  final library = ref.read(libraryProvider).requireValue;
  final notifier = ref.read(libraryProvider.notifier);
  final printed = library.printed.contains(zine.id);
  showZmSheet<void>(
    context,
    title: zine.name,
    sub: '${zineSummary(zine)}, ${library.tagOf(zine).label.toLowerCase()}',
    builder: (ctx) {
      void go(VoidCallback f) {
        Navigator.pop(ctx);
        f();
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ListItem(icon: 'edit', title: 'Edit', onTap: () => go(() => openEditor(context, zine.id))),
        if (preview) ListItem(icon: 'book', title: 'Preview', onTap: () => go(() => openPreview(context, zine.id))),
        ListItem(icon: 'print', title: 'Print or share', onTap: () => go(() => openPrintCheck(context, zine.id))),
        ListItem(icon: 'fold', title: 'How to fold', onTap: () => go(() => openFoldHelp(context, zine))),
        ListItem(icon: 'check', title: printed ? 'Mark as a draft' : 'Mark as printed', onTap: () => go(() => notifier.setPrinted(zine.id, !printed))),
        if (library.shelfPhotos.containsKey(zine.id))
          ListItem(icon: 'image', title: 'Show the drawn cover again', onTap: () => go(() => notifier.removeShelfPhoto(zine.id))),
        ListItem(icon: 'rename', title: 'Rename', onTap: () => go(() => renameFlow(context, ref, zine))),
        ListItem(
          icon: 'format',
          title: 'Change format',
          onTap: () => go(() async {
            final choice = await pickFormat(context, ref, zine);
            if (choice != null) await notifier.changeFormat(zine, choice.format, choice.pageCount);
          }),
        ),
        ListItem(
          icon: 'copy',
          title: 'Duplicate',
          onTap: () => go(() async {
            final copy = await notifier.duplicate(zine);
            onFocus?.call(copy.id);
            if (context.mounted) toast(context, 'Duplicated ${zine.name}.');
          }),
        ),
        ListItem(
          icon: 'trash',
          title: 'Delete',
          danger: true,
          onTap: () => go(() async {
            if (await deleteZineFlow(context, ref, zine)) onDeleted?.call();
          }),
        ),
      ]);
    },
  );
}

/// Mini-zines get the 3D walkthrough; booklets get pictures (D4c). After
/// printing ([thenFolded]) the end of the guide leads on to the finished zine.
Future<void> openFoldHelp(BuildContext context, Zine zine, {bool thenFolded = false}) async {
  final guide = zine.format == ZineFormat.mini ? openFoldTutorial(context, zine.id) : openFoldSteps(context, mini: false);
  final done = await guide;
  if (done && thenFolded && context.mounted) await openFolded(context, zine.id);
}

/// The steps as pictures. True when they were followed to the end.
Future<bool> openFoldSteps(BuildContext context, {required bool mini, String? note}) async {
  final steps = foldSteps(mini: mini);
  final done = await showZmSheet<bool>(
    context,
    title: mini ? 'How to fold a mini-zine' : 'How to fold a booklet',
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (note != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(note, style: zmNoteInk)),
      for (var i = 0; i < steps.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              color: Zm.lemonSoft,
              padding: const EdgeInsets.all(8),
              child: AspectRatio(aspectRatio: 1.6, child: SvgPicture.string(steps[i].svg)),
            ),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 28,
                height: 28,
                color: Zm.solid,
                child: Center(
                  child: Text('${i + 1}', style: zmLabel.copyWith(color: Zm.onSolid)),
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
      ZmButton(label: 'It is folded', wide: true, onPressed: () => Navigator.pop(ctx, true)),
    ]),
  );
  return done ?? false;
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
              child: OptionCard(
                leading: ZmIcon(f == ZineFormat.mini ? 'fold' : 'book', size: 28, color: Zm.text),
                title: title,
                text: text,
                selected: f == format,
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
