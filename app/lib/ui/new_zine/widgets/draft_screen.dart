// A finished draft from a few photos: change the order, the title, the words
// and the edges, then keep it.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/app_services.dart';
import '../../../data/services/starters.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../domain/editing/page_order.dart';
import '../../../domain/editing/text_rules.dart';
import '../../../platform/images/photo_import.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/page_grid.dart';
import '../../core/theme.dart';
import '../../core/tips.dart';
import '../../core/zm_widgets.dart';
import '../../editor/widgets/photo_picker.dart';

const draftPhotoLimit = 8;

/// Photos already stored for a zine that doesn't exist yet.
class DraftPhotos {
  const DraftPhotos(this.zineId, this.ids);
  final String zineId;
  final List<String> ids;

  Future<void> discard(AppServices services) async {
    for (final id in ids) {
      services.previews.evict(id);
      await services.images.deleteImage(id);
    }
  }
}

/// Opens the phone's photo picker and stores what was picked. Null when
/// nothing usable came back.
Future<DraftPhotos?> pickDraftPhotos(BuildContext context, WidgetRef ref) async {
  final services = ref.read(appServicesProvider);
  final files = await pickPhotos(draftPhotoLimit);
  if (files.isEmpty || !context.mounted) return null;
  // The route may be gone by the time the photos are in.
  final nav = Navigator.of(context, rootNavigator: true);
  unawaited(showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Zm.text)),
          const SizedBox(width: 16),
          Expanded(child: Text(files.length == 1 ? 'Adding your photo' : 'Adding ${files.length} photos', style: zmBody)),
        ]),
      ),
    ),
  ));
  final zineId = uid('z');
  final ids = <String>[];
  var failed = 0;
  for (final bytes in files) {
    try {
      final rec = await services.importer.importBytes(bytes, zineId);
      await services.images.putImage(rec);
      ids.add(rec.id);
    } on PhotoImportError {
      failed++;
    }
  }
  nav.pop();
  if (failed > 0 && context.mounted) {
    toast(context, failed == 1 ? 'One photo couldn’t be opened. Save it as a JPEG and try again.' : '$failed photos couldn’t be opened. Save them as JPEG and try again.', error: true);
  }
  return ids.isEmpty ? null : DraftPhotos(zineId, ids);
}

class DraftScreen extends ConsumerStatefulWidget {
  const DraftScreen({super.key, required this.photos});
  final DraftPhotos photos;

  @override
  ConsumerState<DraftScreen> createState() => _DraftScreenState();
}

class _DraftScreenState extends ConsumerState<DraftScreen> {
  late final AppServices _services = ref.read(appServicesProvider);
  late Zine _zine;
  late final TextEditingController _title;
  var _words = DraftWords.captions;
  var _fullPage = true;
  bool _kept = false;

  @override
  void initState() {
    super.initState();
    final own = ref.read(libraryProvider).value?.zines.where((z) => z.sample != true).length ?? 0;
    final title = 'Issue No. ${own + 1}';
    _title = TextEditingController(text: title);
    final blank = createZine(CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: defaultPaper, name: title));
    _zine = draftFromPhotos(blank.copyWith(id: widget.photos.zineId), widget.photos.ids);
    _services.previews.load(widget.photos.ids);
  }

  @override
  void dispose() {
    _title.dispose();
    // Left without keeping it: the photos go too.
    if (!_kept) unawaited(widget.photos.discard(_services));
    super.dispose();
  }

  void _shuffle() {
    final random = math.Random();
    var next = _zine;
    for (var p = 2; p < _zine.pageCount - 1; p++) {
      next = movePage(next, p + random.nextInt(_zine.pageCount - p), p);
    }
    setState(() => _zine = next);
  }

  void _setTitle(String text) {
    final title = filterPrintable(text).text;
    final name = title.trim();
    final pages = List.of(_zine.pages);
    pages[0] = pages[0].copyWith(title: title);
    setState(() => _zine = _zine.copyWith(name: name.isEmpty ? 'Untitled zine' : name, pages: pages));
  }

  Future<void> _keep() async {
    setState(() => _kept = true);
    final now = DateTime.now().millisecondsSinceEpoch;
    await ref.read(libraryProvider.notifier).add(_zine.copyWith(createdAt: now, updatedAt: now));
    if (mounted) await openEditor(context, _zine.id, page: 2, fresh: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ZmBackground(
        child: TipHost(
          tip: Tip.draft,
          child: Column(children: [
            SafeArea(
              bottom: false,
              child: ZmHeader(title: 'Your draft', actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: ZmButton(label: 'Shuffle', kind: ZmButtonKind.onDesk, small: true, onPressed: _shuffle),
                ),
              ]),
            ),
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 14), children: [
                PageGrid(zine: _zine, previews: _services.previews, onMove: (a, b) => setState(() => _zine = movePage(_zine, a, b))),
                const SizedBox(height: 12),
                Text('Hold a page and drag it to change the order.', textAlign: TextAlign.center, style: zmNote),
              ]),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.5),
              child: Container(
                decoration: BoxDecoration(color: Zm.surface, boxShadow: Zm.paperShadow),
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(18, 16, 18, 12 + MediaQuery.paddingOf(context).bottom),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Title on the cover', style: zmLabel),
                    const SizedBox(height: 6),
                    TextField(
                      key: const Key('draft-title'),
                      controller: _title,
                      maxLength: textLimits.title,
                      onChanged: _setTitle,
                      style: zmField,
                      decoration: zmFieldDecoration(),
                    ),
                    const SizedBox(height: 12),
                    Text('Words', style: zmLabel),
                    const SizedBox(height: 6),
                    Segmented<DraftWords>(
                      label: 'Words',
                      options: [for (final w in DraftWords.values) SegOption(w, w.label)],
                      value: _words,
                      onChanged: (w) => setState(() {
                        _words = w;
                        _zine = withDraftWords(_zine, w);
                      }),
                    ),
                    const SizedBox(height: 12),
                    Text('Edges', style: zmLabel),
                    const SizedBox(height: 6),
                    Segmented<bool>(
                      label: 'Edges',
                      options: const [SegOption(true, 'Full page'), SegOption(false, 'White border')],
                      value: _fullPage,
                      onChanged: (v) => setState(() {
                        _fullPage = v;
                        // Turning full page off also clears the title's style.
                        _zine = withDraftWords(_zine.withFullBleed(v), _words);
                      }),
                    ),
                    const SizedBox(height: 14),
                    ZmButton(key: const Key('keep-draft'), label: 'Keep this draft', wide: true, onPressed: _kept ? null : _keep),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
