// One starter, page by page, before using it.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/starters.dart';
import '../../../domain/core/model.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/page_canvas.dart';
import '../../core/page_grid.dart' show pageName;
import '../../core/page_turn.dart';
import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import 'new_zine_screen.dart';

class StarterScreen extends ConsumerStatefulWidget {
  const StarterScreen({super.key, required this.starter});
  final Starter starter;

  @override
  ConsumerState<StarterScreen> createState() => _StarterScreenState();
}

class _StarterScreenState extends ConsumerState<StarterScreen> {
  late final Zine _zine = starterZine(widget.starter);
  late final List<List<int>> _spreads = spreadsOf(_zine);
  int _at = 1;

  @override
  void initState() {
    super.initState();
    ref.read(appServicesProvider).previews.load(pictureKeysOf(_zine));
  }

  @override
  Widget build(BuildContext context) {
    final previews = ref.read(appServicesProvider).previews;
    final s = zinePageSize(_zine);
    final aspect = s.widthMm / s.heightMm;
    Widget page(int p) => Expanded(
          child: Stack(children: [
            PageCanvas(zine: _zine, page: p, previews: previews),
            if (p > 1 && p < _zine.pageCount) Positioned.fill(child: PageFold(left: p.isOdd)),
          ]),
        );
    return Scaffold(
      body: ZmBackground(
        child: SafeArea(
          child: Column(children: [
            ZmHeader(title: widget.starter.name),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: aspect * 2,
                    child: PageTurn(
                      index: _at,
                      count: _spreads.length,
                      onChanged: (i) => setState(() => _at = i),
                      builder: (context, i) => Row(children: [
                        if (i == 0) const Spacer(),
                        for (final p in _spreads[i]) page(p),
                        if (i == _spreads.length - 1) const Spacer(),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Row(children: [
                  for (var p = 1; p <= _zine.pageCount; p++)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: _spreads[_at].contains(p),
                        label: pageName(_zine, p),
                        excludeSemantics: true,
                        onTap: () => _show(p),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _show(p),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(3, 6, 3, 6),
                            decoration: BoxDecoration(
                              border: Border(bottom: BorderSide(color: _spreads[_at].contains(p) ? Zm.action : Colors.transparent, width: 4)),
                            ),
                            child: PageCanvas(zine: _zine, page: p, previews: previews),
                          ),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Column(children: [
                Text(widget.starter.title, textAlign: TextAlign.center, style: zmBig),
                const SizedBox(height: 6),
                Text('Mini-zine, 8 pages. Swap in your own photos and words.', textAlign: TextAlign.center, style: zmNote),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
              child: ZmButton(
                key: const Key('use-starter'),
                label: 'Use this starter',
                wide: true,
                onPressed: () => openDetails(context, starter: widget.starter),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  void _show(int page) => setState(() => _at = _spreads.indexWhere((s) => s.contains(page)));
}
