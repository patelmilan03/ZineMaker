// A swipeable pager with a page-turn animation hinged at the spine (the
// vertical centre line): turning forward, the old right half lifts and folds
// over to the left, then the new left half comes down onto the left side,
// like a real book; turning back mirrors it. Same rotateY + shading the 3D
// preview uses for its leaves. Reusable: the editor
// flips spreads with it, and a later booklet view can flip leaves.
//
// Swipes are read from raw pointer events (a Listener), not a drag gesture
// recognizer, so children keep their own taps, pans and pinches. A child can
// call PageTurn.blockSwipe(context) on pointer down (e.g. when the finger
// lands on a photo it will move) to stop that gesture from turning the page.

import 'dart:math' as math;

import 'package:flutter/material.dart';

class PageTurn extends StatefulWidget {
  const PageTurn({
    super.key,
    required this.index,
    required this.count,
    required this.onChanged,
    required this.builder,
    this.duration = const Duration(milliseconds: 420),
    this.minSwipe = 56,
  });

  /// The page shown now.
  final int index;
  final int count;

  /// Called with index ± 1 after a swipe; the parent changes [index].
  final ValueChanged<int> onChanged;
  final Widget Function(BuildContext context, int index) builder;
  final Duration duration;

  /// Horizontal travel (logical px) a swipe needs.
  final double minSwipe;

  /// Stops the gesture that is starting now from turning the page.
  static void blockSwipe(BuildContext context) => context.findAncestorStateOfType<_PageTurnState>()?._blocked = true;

  @override
  State<PageTurn> createState() => _PageTurnState();
}

class _PageTurnState extends State<PageTurn> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(vsync: this, duration: widget.duration);
  int? _from; // page folding away while animating
  Widget? _oldPage, _newPage; // cached for the current turn
  int _dir = 1; // 1 = forward (next), -1 = back

  final Map<int, Offset> _down = {};
  bool _blocked = false;
  bool _multi = false;

  @override
  void didUpdateWidget(PageTurn old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) {
      final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (reduce) {
        _from = null;
        return;
      }
      _from = old.index;
      _oldPage = null;
      _newPage = null;
      _dir = widget.index > old.index ? 1 : -1;
      _anim.forward(from: 0).whenComplete(() {
        if (mounted) setState(() => _from = null);
      });
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  // Children see a pointer down before this Listener does (hit-test order),
  // so a block set by a child must survive this down; it is cleared once
  // every finger is up.
  void _onDown(PointerDownEvent e) {
    if (_down.isNotEmpty) _multi = true;
    _down[e.pointer] = e.position;
  }

  void _onUp(PointerUpEvent e) {
    final start = _down.remove(e.pointer);
    final ok = start != null && !_blocked && !_multi;
    if (_down.isEmpty) {
      _blocked = false;
      _multi = false;
    }
    if (!ok) return;
    final d = e.position - start;
    if (d.dx.abs() < widget.minSwipe || d.dx.abs() < d.dy.abs() * 1.5) return;
    final next = widget.index + (d.dx < 0 ? 1 : -1);
    if (next < 0 || next >= widget.count) return;
    widget.onChanged(next);
  }

  void _onCancel(PointerCancelEvent e) {
    _down.remove(e.pointer);
    if (_down.isEmpty) {
      _blocked = false;
      _multi = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.builder(context, widget.index);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _onDown,
      onPointerUp: _onUp,
      onPointerCancel: _onCancel,
      child: AnimatedBuilder(
        animation: _anim,
        child: current,
        builder: (context, child) {
          final from = _from;
          // Same tree shape whether turning or not, so the live page keeps
          // its state (and is not rebuilt) when a turn starts or ends.
          if (from == null || !_anim.isAnimating) {
            return Stack(fit: StackFit.passthrough, children: [RepaintBoundary(child: child!)]);
          }
          final t = Curves.easeInOutCubic.transform(_anim.value);
          final fwd = _dir > 0;
          // The half that leaves (old right half going forward) and the half
          // that arrives (new left half going forward), both hinged at the spine.
          final leaving = fwd ? _Half.right : _Half.left;
          final arriving = fwd ? _Half.left : _Half.right;
          final firstPhase = t < 0.5;
          final k = firstPhase ? t * 2 : (t - 0.5) * 2; // 0..1 within the phase
          final sign = fwd ? -1.0 : 1.0;
          final angle = firstPhase ? sign * (math.pi / 2) * k : -sign * (math.pi / 2) * (1 - k);
          final shade = math.sin(angle.abs()) * 0.3;
          // Built once per turn, not every frame.
          final oldPage = _oldPage ??= KeyedSubtree(key: ValueKey('turning-$from'), child: widget.builder(context, from));
          final newPage = _newPage ??= KeyedSubtree(key: ValueKey('arriving-${widget.index}'), child: widget.builder(context, widget.index));
          Widget half(Widget w, _Half h) => ClipRect(clipper: _HalfClipper(h), child: w);
          Widget hinged(Widget w) => Transform(
                alignment: Alignment.center, // the spine
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.0012)
                  ..rotateY(angle),
                // Shade only the page's own pixels (srcATop), so the empty
                // stage around the page stays transparent (#66).
                child: shade > 0.01
                    ? ColorFiltered(colorFilter: ColorFilter.mode(Colors.black.withValues(alpha: shade), BlendMode.srcATop), child: w)
                    : w,
              );
          return Stack(
            fit: StackFit.passthrough,
            children: [
              RepaintBoundary(child: child!), // the new spread, live, underneath
              // The old spread's side the turning page will land on stays until covered.
              Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: half(oldPage, arriving)))),
              Positioned.fill(
                child: IgnorePointer(
                  child: firstPhase
                      ? hinged(RepaintBoundary(child: half(oldPage, leaving)))
                      : hinged(RepaintBoundary(child: half(newPage, arriving))),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _Half { left, right }

class _HalfClipper extends CustomClipper<Rect> {
  const _HalfClipper(this.half);
  final _Half half;

  @override
  Rect getClip(Size size) =>
      half == _Half.left ? Rect.fromLTWH(0, 0, size.width / 2, size.height) : Rect.fromLTWH(size.width / 2, 0, size.width / 2, size.height);

  @override
  bool shouldReclip(_HalfClipper old) => old.half != half;
}
