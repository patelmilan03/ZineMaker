// Short tips on the real screens, each shown once (Penpot page 16). They
// replace the step-by-step tour: one card per screen, and a way to turn them
// all off. "Show the tips again" in the menu starts over.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/zine_repository.dart';
import 'app_providers.dart';
import 'theme.dart';
import 'zm_widgets.dart';

enum Tip {
  home('This is your mat', 'Swipe through your zines. Tap the one in front to open it.'),
  preview('Flip through it', 'Swipe across the book, or tap either side of it.'),
  editor('Tap a page to edit it', 'The tools below change with what you tap. Swipe sideways to turn the page.'),
  draft('Change the order', 'Hold a page and drag it to where you want it. The covers stay where they are.');

  const Tip(this.head, this.text);
  final String head;
  final String text;
}

const tipsMetaKey = 'tips';

Future<Set<String>> _seen(ZineRepository repo) async => {...((await repo.getMeta(tipsMetaKey) as List?) ?? const []).cast<String>()};

/// Goes up when the tips are asked for again, so an open screen shows its own.
final _again = ValueNotifier(0);

Future<void> showTipsAgain(ZineRepository repo) async {
  await repo.setMeta(tipsMetaKey, const <String>[]);
  _again.value++;
}

/// Shows [tip] over [child] the first time the screen is open.
class TipHost extends ConsumerStatefulWidget {
  const TipHost({super.key, required this.tip, required this.child, this.enabled = true});

  final Tip tip;
  final Widget child;
  final bool enabled;

  @override
  ConsumerState<TipHost> createState() => _TipHostState();
}

class _TipHostState extends ConsumerState<TipHost> {
  Timer? _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _again.addListener(_plan);
    _plan();
  }

  @override
  void didUpdateWidget(TipHost old) {
    super.didUpdateWidget(old);
    if (widget.enabled && !old.enabled) _plan();
  }

  void _plan() {
    _timer?.cancel();
    if (!widget.enabled) return;
    // After the screen has arrived.
    _timer = Timer(const Duration(milliseconds: 700), () async {
      final seen = await _seen(ref.read(appServicesProvider).repo);
      if (!mounted || seen.contains(widget.tip.name) || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      setState(() => _shown = true);
    });
  }

  @override
  void dispose() {
    _again.removeListener(_plan);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _done({bool all = false}) async {
    setState(() => _shown = false);
    final repo = ref.read(appServicesProvider).repo;
    final seen = await _seen(repo);
    await repo.setMeta(tipsMetaKey, all ? [for (final t in Tip.values) t.name] : [...seen, widget.tip.name]);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: !_shown,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && _shown) _done();
        },
        child: Stack(children: [
          widget.child,
          if (_shown)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _done,
                child: ColoredBox(
                  color: Zm.shadow.withValues(alpha: 0.45),
                  child: Center(child: Padding(padding: const EdgeInsets.all(14), child: _card())),
                ),
              ),
            ),
        ]),
      );

  Widget _card() => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Material(
          key: const Key('tip'),
          color: Zm.lemon,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                liveRegion: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.tip.head, style: zmH2.copyWith(color: Zm.onLemon)),
                  const SizedBox(height: 4),
                  Text(widget.tip.text, style: zmBody.copyWith(color: Zm.onLemon)),
                ]),
              ),
              const SizedBox(height: 12),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                LinkButton(label: 'Turn tips off', color: Zm.onLemon, onPressed: () => _done(all: true)),
                ZmButton(key: const Key('tip-ok'), label: 'Got it', kind: ZmButtonKind.dark, small: true, onPressed: _done),
              ]),
            ]),
          ),
        ),
      );
}
