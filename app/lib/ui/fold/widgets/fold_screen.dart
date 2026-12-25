// How to fold, for someone whose hands are full of paper. First it asks how
// to change steps (voice, volume buttons), then it shows the guide: in 3D for
// a mini-zine, as pictures for a booklet. The screen stays on throughout.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../data/services/hands_free.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/imposition.dart' show impose;
import '../../../domain/core/model.dart';
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../export/widgets/sheet_painter.dart';
import '../diagrams.dart';
import 'steps_view.dart';
import 'tutorial_view.dart';

const _metaKey = 'handsFree';

/// Below the guide's own header row.
const _chipTop = 64.0;

class FoldScreen extends ConsumerStatefulWidget {
  const FoldScreen({super.key, this.zineId});

  /// The zine to fold, or null to practise on a mini-zine without one.
  final String? zineId;

  @override
  ConsumerState<FoldScreen> createState() => _FoldScreenState();
}

class _FoldScreenState extends ConsumerState<FoldScreen> with WidgetsBindingObserver {
  late final HandsFree _hands = ref.read(appServicesProvider).hands;
  late final Zine? _zine = widget.zineId == null ? null : ref.read(libraryProvider).value?.byId(widget.zineId!);
  late bool _model = _mini && _zine != null && TutorialHost.available;
  late final StreamSubscription<HandsEvent> _events;
  final _commands = SpokenCommands();
  final _tutorial = GlobalKey<TutorialViewState>();
  final _steps = GlobalKey<StepsViewState>();

  bool _voice = true, _volume = true;
  bool? _canListen; // null until the phone has answered
  bool _folding = false; // past the first screen
  bool _left = false;
  bool _paused = false; // stopped listening because the app went out of sight
  String? _note;

  VoiceStart? _listening; // null while starting
  int _turn = 0; // the latest try at listening
  String? _heard;
  Timer? _heardTimer;

  bool get _mini => _zine?.format != ZineFormat.booklet;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _events = _hands.events.listen(_onEvent);
    _load();
  }

  Future<void> _load() async {
    final saved = await ref.read(appServicesProvider).repo.getMeta(_metaKey) as Map?;
    final can = await _hands.voiceAvailable().catchError((Object _) => false);
    if (!mounted) return;
    setState(() {
      _voice = saved?['voice'] != false;
      _volume = saved?['volume'] != false;
      _canListen = can;
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _events.cancel();
    _heardTimer?.cancel();
    if (_folding) _release();
    super.dispose();
  }

  void _release() {
    _hands.stopListening().ignore();
    _hands.volumeKeys(false).ignore();
    _hands.keepAwake(false).ignore();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_folding || !_voice) return;
    // Never listens while the app is out of sight. Android's own question
    // about the microphone only makes the app inactive, not paused.
    if (state == AppLifecycleState.paused) {
      _paused = true;
      _hands.stopListening().ignore();
    } else if (state == AppLifecycleState.resumed && _paused) {
      _paused = false;
      if (_listening != VoiceStart.denied && _listening != VoiceStart.blocked) _listen();
    }
  }

  void _choose({bool? voice, bool? volume}) {
    setState(() {
      _voice = voice ?? _voice;
      _volume = volume ?? _volume;
    });
    _save(voice: _voice);
  }

  void _save({required bool voice}) => ref.read(appServicesProvider).repo.setMeta(_metaKey, {'voice': voice, 'volume': _volume}).ignore();

  void _start() {
    setState(() {
      _voice = _voice && _canListen == true;
      _folding = true;
    });
    _hands.keepAwake(true).ignore();
    if (_volume) _hands.volumeKeys(true).ignore();
    if (_voice) _listen();
  }

  Future<void> _listen() async {
    final turn = ++_turn;
    setState(() => _listening = null);
    final r = await _hands.listen();
    // Left, or asked again, while waiting for an answer.
    if (!mounted || turn != _turn) return;
    setState(() => _listening = r);
    // A no is remembered, so the next visit doesn't ask again by itself.
    _save(voice: r != VoiceStart.denied && r != VoiceStart.blocked);
  }

  void _onEvent(HandsEvent e) {
    if (!_folding || _left) return;
    switch (e) {
      case Heard():
        if (!_voice) return;
        for (final dir in _commands.hear(e)) {
          _say(dir > 0 ? 'next' : 'back');
          _step(dir);
        }
      case VolumePressed(:final up):
        _step(up ? 1 : -1);
      case VoiceStopped():
        setState(() => _listening = VoiceStart.stopped);
    }
  }

  void _say(String word) {
    setState(() => _heard = word);
    _heardTimer?.cancel();
    _heardTimer = Timer(const Duration(milliseconds: 1300), () => setState(() => _heard = null));
  }

  void _step(int dir) => _model ? _tutorial.currentState?.step(dir) : _steps.currentState?.step(dir);

  void _close(bool finished) {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pop(finished);
  }

  void _pictures(String? problem) => setState(() {
        _model = false;
        _note = problem == null ? null : '$problem Here are the steps as pictures.';
      });

  @override
  Widget build(BuildContext context) => _folding ? _guide() : _setup();

  // ---------------------------------------------------------------- first

  Widget _setup() => Scaffold(
        body: ZmBackground(
          child: Column(children: [
            const SafeArea(bottom: false, child: ZmHeader(title: 'How to fold')),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(36, 8, 36, 24),
                  child: Transform.rotate(angle: -0.03, child: _sheet()),
                ),
              ),
            ),
            Container(
              decoration: Zm.panelBox(raised: true),
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(18, 20, 18, 14 + MediaQuery.paddingOf(context).bottom),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Your hands will be busy', style: zmH1),
                  const SizedBox(height: 6),
                  Text('Prop the phone up. The screen stays on until you finish.', style: zmBody),
                  const SizedBox(height: 12),
                  ZmSwitchRow(
                    key: const Key('hands-voice'),
                    icon: 'mic',
                    title: 'Say “next” or “back”',
                    note: _canListen == false
                        ? 'This phone can’t recognise speech by itself.'
                        : 'Listening happens on the phone. Nothing is recorded.',
                    value: _voice && _canListen != false,
                    onChanged: _canListen == false ? null : (on) => _choose(voice: on),
                  ),
                  ZmSwitchRow(
                    key: const Key('hands-volume'),
                    icon: 'volume',
                    title: 'Press a volume button',
                    note: 'Up is next, down is back.',
                    value: _volume,
                    onChanged: (on) => _choose(volume: on),
                  ),
                  const SizedBox(height: 10),
                  ZmButton(key: const Key('start-folding'), label: 'Start folding', wide: true, onPressed: _canListen == null ? null : _start),
                ]),
              ),
            ),
          ]),
        ),
      );

  /// The sheet as it comes out of the printer.
  Widget _sheet() {
    final zine = _zine;
    if (zine == null) {
      return DecoratedBox(
        decoration: BoxDecoration(color: Zm.lemonSoft, boxShadow: Zm.paperShadow),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: AspectRatio(aspectRatio: 1.65, child: SvgPicture.string(miniCardDiagram(), excludeFromSemantics: true)),
        ),
      );
    }
    final plan = impose(zine.format, zine.pageCount, zine.paper);
    return AspectRatio(
      aspectRatio: plan.sheetWidthMm / plan.sheetHeightMm,
      child: DecoratedBox(
        decoration: BoxDecoration(boxShadow: Zm.paperShadow),
        child: RepaintBoundary(
          child: CustomPaint(painter: SheetPainter(zine: zine, plan: plan, sideIndex: 0, previews: ref.read(appServicesProvider).previews)),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- guide

  Widget _guide() => AnnotatedRegion<SystemUiOverlayStyle>(
        value: zmBars(Zm.onMat),
        child: Scaffold(
          backgroundColor: Zm.surface,
          body: ZmBackground(
            child: SafeArea(
              bottom: false,
              child: Stack(children: [
                Positioned.fill(
                  child: _model
                      // The page draws the mat, its header and the paper with the folds;
                      // the strips behind the system bars carry on in the same colours.
                      ? Column(children: [
                          Expanded(child: TutorialView(key: _tutorial, zine: _zine!, onClose: _close, onPictures: _pictures)),
                          Container(height: MediaQuery.viewPaddingOf(context).bottom, color: Zm.surface),
                        ])
                      : StepsView(key: _steps, mini: _mini, note: _note, onClose: _close),
                ),
                Positioned(top: _chipTop, left: 18, right: 18, child: Center(child: _chip())),
              ]),
            ),
          ),
        ),
      );

  /// What the guide listens to right now, and the way back when it can't.
  Widget _chip() {
    if (!_voice) return _volume ? const _HandsChip(icon: 'volume', text: 'Volume up for next') : const SizedBox.shrink();
    if (_heard != null) return _HandsChip(icon: 'mic', text: 'Heard “$_heard”', lit: true);
    return switch (_listening) {
      null => const _HandsChip(icon: 'mic', text: 'Getting ready to listen'),
      VoiceStart.listening => const _HandsChip(icon: 'mic', text: 'Say “next” or “back”'),
      VoiceStart.denied => _HandsChip(icon: 'mic', text: 'Allow the microphone', onTap: _listen),
      VoiceStart.blocked => _HandsChip(
          icon: 'mic',
          text: 'Allow the microphone in Settings',
          onTap: () {
            // Coming back from there tries again.
            _listening = VoiceStart.stopped;
            _hands.openSettings().ignore();
          },
        ),
      VoiceStart.downloading => _HandsChip(icon: 'mic', text: 'Voice is downloading. Try again', onTap: _listen),
      VoiceStart.stopped => _HandsChip(icon: 'mic', text: 'Not listening. Tap to try again', onTap: _listen),
      VoiceStart.unavailable => _HandsChip(icon: _volume ? 'volume' : 'mic', text: _volume ? 'No voice here. Volume up for next' : 'This phone can’t listen'),
    };
  }
}

class _HandsChip extends StatelessWidget {
  const _HandsChip({required this.icon, required this.text, this.lit = false, this.onTap});

  final String icon, text;

  /// A command was just heard.
  final bool lit;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = lit ? Zm.onAction : Zm.onSolid;
    return Semantics(
      liveRegion: true,
      button: onTap != null,
      child: Material(
        key: const Key('hands-chip'),
        color: lit ? Zm.action : Zm.solid,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: onTap == null ? 36 : 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                ZmIcon(icon, size: 18, color: fg),
                const SizedBox(width: 8),
                Flexible(child: Text(text, style: zmLabel.copyWith(color: fg))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
