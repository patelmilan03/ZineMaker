// The folds as pictures, one at a time: how booklets are explained, and how a
// mini-zine is when the 3D guide can't run or isn't wanted.

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../core/theme.dart';
import '../../core/zm_widgets.dart';
import '../diagrams.dart';

class StepsView extends StatefulWidget {
  const StepsView({super.key, required this.mini, required this.onClose, this.note});

  final bool mini;

  /// Why these pictures are here, said above the first step.
  final String? note;

  /// The guide was left; true from the button after the last step.
  final void Function(bool finished) onClose;

  @override
  State<StepsView> createState() => StepsViewState();
}

class StepsViewState extends State<StepsView> {
  late final _steps = foldSteps(mini: widget.mini);
  int _at = 0;

  bool get _last => _at == _steps.length - 1;

  void _goTo(int i) => setState(() => _at = i.clamp(0, _steps.length - 1));

  /// One step on (1) or back (-1), as if its button was pressed.
  void step(int dir) => dir > 0 && _last ? widget.onClose(true) : _goTo(_at + dir);

  @override
  Widget build(BuildContext context) {
    final now = _steps[_at];
    return Column(children: [
      ZmHeader(title: widget.mini ? 'How to fold a mini-zine' : 'How to fold a booklet', onBack: () => widget.onClose(false)),
      Expanded(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 48, 18, 18),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Zm.motion,
              child: DecoratedBox(
                key: ValueKey(_at),
                decoration: BoxDecoration(color: Zm.lemonSoft, boxShadow: Zm.paperShadow),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: AspectRatio(aspectRatio: 1.6, child: SvgPicture.string(now.svg, excludeFromSemantics: true)),
                ),
              ),
            ),
          ),
        ),
      ),
      Container(
        decoration: Zm.panelBox(raised: true),
        padding: EdgeInsets.fromLTRB(18, 16, 18, 12 + MediaQuery.viewPaddingOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ExcludeSemantics(
            child: Row(children: [
              for (var i = 0; i < _steps.length; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: ColoredBox(color: i <= _at ? Zm.text : Zm.subtle, child: const SizedBox(height: 5))),
              ],
            ]),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 150),
            child: Semantics(
              liveRegion: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (widget.note != null && _at == 0) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(widget.note!, style: zmNoteInk)),
                Text('Step ${_at + 1} of ${_steps.length}', style: zmNoteInk),
                const SizedBox(height: 4),
                Text(now.title, style: zmH1),
                const SizedBox(height: 6),
                Text(now.text, style: zmBody),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            ZmButton(label: 'Back', kind: ZmButtonKind.secondary, onPressed: _at == 0 ? null : () => step(-1)),
            const SizedBox(width: 10),
            Expanded(child: ZmButton(key: const Key('fold-next'), label: _last ? 'It is folded' : 'Next step', wide: true, onPressed: () => step(1))),
          ]),
        ]),
      ),
    ]);
  }
}
