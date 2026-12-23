// 3D preview: the folded zine as a book you can page through (the demo's
// ui/preview.js), with Transform widgets and our renderer (D4b).

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/imposition.dart' show Leaf, leaves;
import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/render/render.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/page_canvas.dart';
import '../../core/theme.dart';
import '../../core/tips.dart';
import '../../core/zm_widgets.dart';

const _turnMs = 760;

class PreviewScreen extends ConsumerStatefulWidget {
  const PreviewScreen({super.key, required this.zineId, this.from = From.home, this.page = 1});

  final String zineId;
  final From from;
  final int page;

  @override
  ConsumerState<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends ConsumerState<PreviewScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: _turnMs));
  int _turned = 0;
  int? _animLeaf; // the leaf turning right now
  int _animDir = 1;

  @override
  void initState() {
    super.initState();
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (zine != null) {
      final n = leaves(zine.pageCount).length;
      // Start where the editor was, if it was on an inner spread.
      if (widget.page > 1) _turned = math.min(n, widget.page ~/ 2);
      if (widget.page == zine.pageCount) _turned = n;
      ref.read(appServicesProvider).previews.load(imageIdsOf(zine));
    }
    _anim.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _animLeaf = null);
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  int _pageForTurn(Zine z, int n) {
    if (_turned == 0) return 1;
    if (_turned >= n) return z.pageCount;
    return _turned * 2;
  }

  void _turn(int dir, int n) {
    final next = (_turned + dir).clamp(0, n);
    if (next == _turned) return;
    if (_anim.isAnimating && _anim.value < 0.45) return; // let a turn get going before the next
    final reduce = MediaQuery.of(context).disableAnimations;
    setState(() {
      _animLeaf = reduce ? null : (dir > 0 ? _turned : _turned - 1);
      _animDir = dir;
      _turned = next;
    });
    if (!reduce) _anim.forward(from: 0);
  }

  void _jump(int to) => setState(() {
        _animLeaf = null;
        _turned = to;
      });

  @override
  Widget build(BuildContext context) {
    final zine = ref.watch(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return const Scaffold(body: ZmBackground(child: SizedBox.expand()));
    final previews = ref.read(appServicesProvider).previews;
    final ls = leaves(zine.pageCount);
    final n = ls.length;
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
                const SingleActivator(LogicalKeyboardKey.arrowRight): () => _turn(1, n),
                const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _turn(-1, n),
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
                      onIncrease: () => _turn(1, n),
                      onDecrease: () => _turn(-1, n),
                      child: GestureDetector(
                        key: const Key('book'),
                        behavior: HitTestBehavior.opaque,
                        onPanEnd: (d) {
                          final v = d.velocity.pixelsPerSecond.dx;
                          if (v.abs() > 120) _turn(v < 0 ? 1 : -1, n);
                        },
                        onTapUp: (d) => _turn(d.localPosition.dx > (context.size?.width ?? 0) / 2 ? 1 : -1, n),
                        child: LayoutBuilder(builder: (context, box) => _book(zine, ls, previews, box)),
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
                          onChanged: (v) => _seek(v.round(), n),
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
  void _seek(int to, int n) {
    if (to == _turned) return;
    (to - _turned).abs() == 1 ? _turn(to - _turned, n) : _jump(to);
  }

  Widget _book(Zine zine, List<Leaf> ls, PreviewCache previews, BoxConstraints box) {
    final n = ls.length;
    final s = zinePageSize(zine);
    final aspect = s.widthMm / s.heightMm;
    final pw = math.min(math.min((box.maxWidth * 0.9) / 2, box.maxHeight * 0.78 * aspect), 420.0).floorToDouble();
    final ph = (pw / aspect).floorToDouble();
    final closedScale = math.max(1.0, math.min(1.6, math.min((box.maxWidth * 0.78) / pw, (box.maxHeight * 0.8) / ph)));
    final closed = _turned == 0 || _turned == n;
    final shift = _turned == 0 ? -pw / 2 : (_turned == n ? pw / 2 : 0.0);
    final scale = closed ? closedScale : 1.0;

    Widget face(int page, {required bool back}) {
      Widget p = SizedBox(
        width: pw,
        height: ph,
        child: CustomPaint(painter: PagePainter(zine: zine, page: page, previews: previews, target: RenderTarget.thumb)),
      );
      if (back) p = Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(-1, 1, 1), child: p);
      return p;
    }

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_anim.value);
        double angleOf(int i) {
          if (i == _animLeaf) {
            // turning forward goes 0 -> -pi, back goes -pi -> 0
            return _animDir > 0 ? -math.pi * t : -math.pi * (1 - t);
          }
          return i < _turned ? -math.pi : 0.0;
        }

        // Right-hand stack (not turned): lower index on top; left-hand stack
        // (turned): higher index on top; the turning leaf above both.
        final right = [for (var i = n - 1; i >= 0; i--) if (i != _animLeaf && i >= _turned) i];
        final left = [for (var i = 0; i < n; i++) if (i != _animLeaf && i < _turned) i];
        final order = [...left, ...right, ?_animLeaf];
        return Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: shift),
            duration: const Duration(milliseconds: _turnMs),
            curve: Zm.ease,
            builder: (context, dx, child) => TweenAnimationBuilder<double>(
              tween: Tween(end: scale),
              duration: const Duration(milliseconds: _turnMs),
              curve: Zm.ease,
              builder: (context, k, child) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..scaleByDouble(k, k, 1, 1)
                  ..translateByDouble(dx, 0, 0, 1),
                child: child,
              ),
              child: child,
            ),
            child: SizedBox(
              width: pw * 2,
              height: ph,
              child: Stack(clipBehavior: Clip.none, children: [
                // shadow under the open book
                Positioned(
                  left: closed ? (_turned == 0 ? pw : 0) : 0,
                  width: closed ? pw : pw * 2,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(boxShadow: [BoxShadow(color: ZmFixed.shade.withAlpha(0x59), blurRadius: 30, offset: Offset(10, 18))]),
                  ),
                ),
                for (final i in order)
                  Positioned(
                    left: pw,
                    top: 0,
                    width: pw,
                    height: ph,
                    child: Transform(
                      alignment: Alignment.centerLeft,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0011)
                        ..rotateY(angleOf(i)),
                      child: angleOf(i) > -math.pi / 2
                          ? _shaded(face(ls[i].front, back: false), angleOf(i))
                          : _shaded(face(ls[i].back, back: true), angleOf(i)),
                    ),
                  ),
              ]),
            ),
          ),
        );
      },
    );
  }

  /// Darken a leaf a little as it stands up, so the turn reads as 3D.
  Widget _shaded(Widget child, double angle) {
    final k = math.sin(angle.abs()).clamp(0.0, 1.0) * 0.28;
    return Stack(children: [
      child,
      if (k > 0.01) Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: k))),
    ]);
  }
}
