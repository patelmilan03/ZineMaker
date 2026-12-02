// A swipeable pager with a page-turn animation: the outgoing page folds
// away around its spine edge while the next one waits underneath, the same
// rotateY + shading the 3D preview uses for its leaves. Reusable: the editor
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
          if (from == null || !_anim.isAnimating) return child!;
          final t = Curves.easeInOutCubic.transform(_anim.value);
          // Forward: the old page folds left around its left edge (the spine).
          // Back: it folds right around its right edge.
          final angle = (_dir > 0 ? -1 : 1) * (math.pi / 2) * t;
          final shade = (math.sin(angle.abs()) * 0.35).clamp(0.0, 1.0);
          return Stack(
            fit: StackFit.passthrough,
            children: [
              child!,
              Positioned.fill(
                child: IgnorePointer(
                  child: Transform(
                    alignment: _dir > 0 ? Alignment.centerLeft : Alignment.centerRight,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0012)
                      ..rotateY(angle),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        KeyedSubtree(key: ValueKey('turning-$from'), child: widget.builder(context, from)),
                        if (shade > 0.01) ColoredBox(color: Colors.black.withValues(alpha: shade * 0.4)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
