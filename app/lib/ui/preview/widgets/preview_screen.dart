// 3D preview: the folded zine as a book you can page through. The book itself
// is in page_flip.dart.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/imposition.dart' show leaves;
import '../../../domain/core/model.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';
import '../../core/tips.dart';
import '../../core/zm_widgets.dart';
import 'page_flip.dart';

class PreviewScreen extends ConsumerStatefulWidget {
  const PreviewScreen({super.key, required this.zineId, this.from = From.home, this.page = 1});

  final String zineId;
  final From from;
  final int page;

  @override
  ConsumerState<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends ConsumerState<PreviewScreen> {
  final _book = GlobalKey<PageFlipBookState>();
  int _turned = 0; // leaves turned, as soon as a turn is decided

  @override
  void initState() {
    super.initState();
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (zine != null) {
      final n = leaves(zine.pageCount).length;
      // Start where the editor was, if it was on an inner spread.
      if (widget.page > 1) _turned = math.min(n, widget.page ~/ 2);
      if (widget.page == zine.pageCount) _turned = n;
      ref.read(appServicesProvider).previews.load(pictureKeysOf(zine));
    }
  }

  int _pageForTurn(Zine z, int n) {
    if (_turned == 0) return 1;
    if (_turned >= n) return z.pageCount;
    return _turned * 2;
  }

  void _turn(int dir) => _book.currentState?.turn(dir);

  void _jump(int to) => _book.currentState?.jump(to);

  @override
  Widget build(BuildContext context) {
    final zine = ref.watch(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final previews = ref.read(appServicesProvider).previews;
    final n = leaves(zine.pageCount).length;
    final where = _turned == 0
        ? 'Front cover'
        : _turned == n
            ? 'Back cover'
            : 'Pages ${_turned * 2} and ${_turned * 2 + 1}';
    final page = _pageForTurn(zine, n);
    void edit() => widget.from == From.editor ? Navigator.pop(context) : openEditor(context, zine.id, page: page, replace: true);
    return Scaffold(
      body: ZmBackground(
        child: TipHost(
          tip: Tip.preview,
          child: SafeArea(
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowRight): () => _turn(1),
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _turn(-1),
                const SingleActivator(LogicalKeyboardKey.home): () => _jump(0),
                const SingleActivator(LogicalKeyboardKey.end): () => _jump(n),
              },
              child: Focus(
                autofocus: true,
                child: Column(children: [
                  ZmHeader(title: zine.name, actions: [
                    ZmIconButton(
                      icon: 'more',
                      label: 'More for this zine',
                      onPressed: () => openMore(context, ref, zine, preview: false, onDeleted: () {
                        if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                      }),
                    ),
                  ]),
                  Expanded(
                    child: Semantics(
                      label: '${zine.name}. Swipe or tap the sides to turn pages.',
                      onIncrease: () => _turn(1),
                      onDecrease: () => _turn(-1),
                      child: KeyedSubtree(
                        key: const Key('book'),
                        child: PageFlipBook(
                          key: _book,
                          zine: zine,
                          previews: previews,
                          initial: _turned,
                          onTurned: (t) => setState(() => _turned = t),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                    child: Column(children: [
                      Semantics(
                        liveRegion: true,
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: where),
                            TextSpan(text: ' of ${zine.pageCount}', style: TextStyle(fontWeight: FontWeight.w500, color: Zm.matPale)),
                          ]),
                          style: zmTitle.copyWith(fontSize: 19),
                        ),
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Zm.action,
                          inactiveTrackColor: Zm.matPale.withValues(alpha: 0.35),
                          thumbColor: Zm.action,
                          overlayColor: Zm.onMat.withValues(alpha: 0.1),
                          trackHeight: 5,
                          tickMarkShape: SliderTickMarkShape.noTickMark,
                          trackShape: const RectangularSliderTrackShape(),
                        ),
                        child: Slider(
                          value: _turned.toDouble(),
                          max: n.toDouble(),
                          divisions: n,
                          semanticFormatterCallback: (_) => where,
                          onChanged: (v) => _seek(v.round()),
                        ),
                      ),
                      Row(children: [
                        Expanded(child: ZmButton(label: 'Fold', kind: ZmButtonKind.onDesk, wide: true, onPressed: () => openFoldHelp(context, zine))),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ZmButton(key: const Key('to-print'), label: 'Print', kind: ZmButtonKind.onDesk, wide: true, onPressed: () => openPrintCheck(context, zine.id)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: ZmButton(label: 'Edit', wide: true, onPressed: edit)),
                      ]),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One step on the slider turns the page; a longer drag jumps.
  void _seek(int to) {
    if (to == _turned) return;
    (to - _turned).abs() == 1 ? _turn(to - _turned) : _jump(to);
  }
}
