// Print check: what is worth a look before using paper. Each line opens the
// editor at the page it is about.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../domain/print/print_check.dart';
import '../../../platform/render/render.dart' show pageTextLayout;
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../editor/view_models/editor_controller.dart' show EditorTab;

class PrintCheckScreen extends ConsumerStatefulWidget {
  const PrintCheckScreen({super.key, required this.zineId});
  final String zineId;

  @override
  ConsumerState<PrintCheckScreen> createState() => _PrintCheckScreenState();
}

class _PrintCheckScreenState extends ConsumerState<PrintCheckScreen> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    // Photo sizes are known once the photos are loaded.
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    ref.read(appServicesProvider).previews.load(zine == null ? const [] : pictureKeysOf(zine)).then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  static String _at(Zine z, int p) => p == 1 ? 'The cover' : p == z.pageCount ? 'The back cover' : 'Page $p';

  static (String, String, String) _words(Zine z, PrintIssue i) => switch (i.kind) {
        PrintIssueKind.soft => ('${_at(z, i.page)} will print soft', 'The photo is small for this page', 'Fix'),
        PrintIssueKind.long => ('${_at(z, i.page)} has too many words', 'The last lines will be cut off', 'Fix'),
        PrintIssueKind.empty when i.page == 1 => ('The cover has no photo', 'It prints with the title only', 'Fill'),
        PrintIssueKind.empty when i.lastPage > i.page => ('Pages ${i.page} to ${i.lastPage} are empty', 'They print as white pages', 'Fill'),
        PrintIssueKind.empty => ('${_at(z, i.page)} is empty', 'It prints as a white page', 'Fill'),
      };

  Future<void> _fix(Zine z, PrintIssue i) async {
    final words = pageRole(z, i.page).name == 'text' || i.kind == PrintIssueKind.long;
    await openEditor(context, z.id, page: i.page, tab: words ? EditorTab.text : EditorTab.photo);
    // Back from fixing: look again.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final zine = ref.watch(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    if (!_ready) {
      return ZmPaperScreen(title: 'Print check', sub: zine.name, children: [Text('Looking at your photos', style: zmH1)]);
    }
    final issues = checkZine(
      zine,
      sizeOf: ref.read(appServicesProvider).previews.sizeOf,
      fits: (p) => pageTextLayout(zine, p)?.fits ?? true,
    );
    final mini = zine.format == ZineFormat.mini;
    void next() => openExport(context, zine.id);
    return ZmPaperScreen(
      title: 'Print check',
      sub: zine.name,
      bar: issues.isEmpty
          ? ZmButton(key: const Key('check-next'), label: 'Go on', wide: true, onPressed: next)
          : Row(children: [
              ZmButton(key: const Key('check-next'), label: 'Print anyway', kind: ZmButtonKind.secondary, onPressed: next),
              const SizedBox(width: 10),
              Expanded(
                child: ZmButton(
                  label: issues.first.page == 1 ? 'Fix the cover' : 'Fix page ${issues.first.page}',
                  wide: true,
                  onPressed: () => _fix(zine, issues.first),
                ),
              ),
            ]),
      children: [
        Text(
          switch (issues.length) { 0 => 'Ready to print', 1 => '1 thing to look at', final n => '$n things to look at' },
          style: zmH1,
        ),
        const SizedBox(height: 14),
        for (final i in issues)
          _row(
            _words(zine, i).$1,
            sub: _words(zine, i).$2,
            action: ZmButton(label: _words(zine, i).$3, kind: ZmButtonKind.secondary, small: true, onPressed: () => _fix(zine, i)),
          ),
        if (!issues.any((i) => i.kind == PrintIssueKind.long)) _row('Words fit on every page'),
        _row('Pages are in printing order'),
        _row(mini ? 'The cut misses every page' : 'Fold and staples are in the middle'),
      ],
    );
  }

  Widget _row(String title, {String? sub, Widget? action}) => Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: Zm.subtle, width: Zm.borderWidth))),
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Container(
            width: 36,
            height: 36,
            color: action == null ? Zm.sunken : Zm.lemon,
            child: Center(child: ZmIcon(action == null ? 'check' : 'warn', size: 22, color: action == null ? Zm.text : Zm.onLemon)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: zmItemTitle),
              if (sub != null) Text(sub, style: zmItemSub),
            ]),
          ),
          if (action != null) ...[const SizedBox(width: 10), action],
        ]),
      );
}
