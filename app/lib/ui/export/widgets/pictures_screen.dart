// Pages as pictures: pick pages, a shape and what lies around the page, then
// save them to the gallery or share them.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/pdf_saver.dart';
import '../../../data/services/posthog_setup.dart';
import '../../../domain/core/model.dart';
import '../../../domain/print/print_units.dart' show safeFilename;
import '../../../domain/print/zip.dart';
import '../../../platform/images/images.dart';
import '../../../platform/pdf/page_pictures.dart';
import '../../core/app_providers.dart';
import '../../core/page_grid.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';

enum _Around {
  mat('Mat'),
  white('White'),
  none('Nothing');

  const _Around(this.label);
  final String label;
}

class PicturesScreen extends ConsumerStatefulWidget {
  const PicturesScreen({super.key, required this.zineId});
  final String zineId;

  @override
  ConsumerState<PicturesScreen> createState() => _PicturesScreenState();
}

class _PicturesScreenState extends ConsumerState<PicturesScreen> {
  final _picked = {1, 2, 3, 4};
  var _shape = PictureShape.square;
  var _around = _Around.mat;
  int? _making; // pictures done so far

  Future<List<NamedFile>?> _make(Zine zine) async {
    final services = ref.read(appServicesProvider);
    final ground = switch (_around) {
      _Around.mat => MatGround(mat: Zm.mat, line: Zm.onMat.withValues(alpha: 0.12), shadow: Zm.shadow.withValues(alpha: 0.5)),
      _Around.white => const WhiteGround(),
      _Around.none => const NoGround(),
    };
    final files = <NamedFile>[];
    setState(() => _making = 0);
    try {
      for (final p in _picked.toList()..sort()) {
        final bytes = await pagePicture(zine, p, shape: _shape, ground: ground, images: PrintImages(services.images), encoder: services.encoder);
        files.add((name: '${safeFilename(zine.name)}-$p.jpg', bytes: bytes));
        if (!mounted) return null;
        setState(() => _making = files.length);
      }
      return files;
    } catch (e) {
      debugPrint('[pictures] $e');
      if (mounted) toast(context, 'The pictures could not be made.', error: true);
      return null;
    } finally {
      if (mounted) setState(() => _making = null);
    }
  }

  void _exported(String method, int count) =>
      captureEvent('zine_pictures_exported', {'method': method, 'picture_count': count, 'shape': _shape.name});

  Future<void> _share(Zine zine) async {
    final files = await _make(zine);
    if (files == null) return;
    final r = await ref.read(appServicesProvider).saver.share(files);
    if (r.ok) _exported('share', files.length);
    if (r.outcome == SaveOutcome.failed && mounted) toast(context, r.message!, error: true);
  }

  Future<void> _save(Zine zine) async {
    final files = await _make(zine);
    if (files == null) return;
    final saver = ref.read(appServicesProvider).saver;
    final many = files.length > 1;
    var r = await saver.saveToGallery(files);
    var where = 'in your gallery';
    if (!r.ok) {
      // Before Android 10 the gallery needs a permission; "Save to" does not.
      r = many ? await saver.save(zipStore(files), '${safeFilename(zine.name)}-pictures.zip') : await saver.save(files.single.bytes, files.single.name);
      where = 'saved';
    }
    if (r.ok) _exported('save', files.length);
    if (!mounted) return;
    if (r.ok) toast(context, many ? '${files.length} pictures are $where.' : 'The picture is $where.');
    if (r.outcome == SaveOutcome.failed) toast(context, r.message ?? 'Couldn’t save the pictures.', error: true);
  }

  @override
  Widget build(BuildContext context) {
    final zine = ref.watch(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final all = _picked.length == zine.pageCount;
    final n = _picked.length;
    final ready = n > 0 && _making == null;
    return Scaffold(
      body: ZmBackground(
        child: Column(children: [
          SafeArea(
            bottom: false,
            child: ZmHeader(title: 'Pictures', actions: [
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ZmButton(
                  label: all ? 'None' : 'All',
                  kind: ZmButtonKind.onDesk,
                  small: true,
                  onPressed: () => setState(() => all ? _picked.clear() : _picked.addAll([for (var p = 1; p <= zine.pageCount; p++) p])),
                ),
              ),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
              child: PageGrid(
                zine: zine,
                previews: ref.read(appServicesProvider).previews,
                picked: _picked,
                onTap: (p) => setState(() => _picked.contains(p) ? _picked.remove(p) : _picked.add(p)),
              ),
            ),
          ),
          Container(
            decoration: Zm.panelBox(raised: true),
            padding: EdgeInsets.fromLTRB(18, 16, 18, 12 + MediaQuery.paddingOf(context).bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Shape', style: zmLabel),
              const SizedBox(height: 6),
              Segmented<PictureShape>(
                label: 'Shape',
                options: [for (final s in PictureShape.values) SegOption(s, s.label)],
                value: _shape,
                onChanged: (s) => setState(() => _shape = s),
              ),
              if (_shape != PictureShape.page) ...[
                const SizedBox(height: 12),
                Text('Around the page', style: zmLabel),
                const SizedBox(height: 6),
                Segmented<_Around>(
                  label: 'Around the page',
                  options: [for (final a in _Around.values) SegOption(a, a.label)],
                  value: _around,
                  onChanged: (a) => setState(() => _around = a),
                ),
              ],
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: ZmButton(key: const Key('pictures-share'), label: 'Share', kind: ZmButtonKind.secondary, wide: true, onPressed: ready ? () => _share(zine) : null)),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ZmButton(
                    key: const Key('pictures-save'),
                    label: _making != null
                        ? 'Making ${_making! + 1 > n ? n : _making! + 1} of $n'
                        : n == 0
                            ? 'Pick a page'
                            : 'Save $n ${n == 1 ? 'picture' : 'pictures'}',
                    wide: true,
                    onPressed: ready ? () => _save(zine) : null,
                  ),
                ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}
