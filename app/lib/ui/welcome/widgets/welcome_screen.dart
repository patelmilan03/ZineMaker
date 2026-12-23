// First launch (Penpot page 16): Staple, a helpful staple, asks three things
// and makes the person's first zine from their photos. Skip goes straight to
// the mat with its three samples.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/starters.dart';
import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/page_canvas.dart';
import '../../core/theme.dart';
import '../../core/theme_controller.dart';
import '../../core/zm_widgets.dart';
import '../../home/widgets/home_screen.dart' show DashedBorder;
import '../../home/widgets/zine_object.dart';
import '../../look/widgets/look_screen.dart' show ThemePicker;
import '../../new_zine/widgets/draft_screen.dart' show DraftPhotos, pickDraftPhotos;

enum _Topic {
  trip('A trip or a walk', 'Small things from a walk'),
  photos('A set of photos', 'Issue No. 1'),
  words('Poems or a story', 'Small Hours');

  const _Topic(this.label, this.title);
  final String label;
  final String title;
}

enum _Step { hello, topic, look, photos, laying, ready }

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key, required this.onDone});

  /// Called with the new zine's id, or null when it was skipped.
  final void Function(String? id) onDone;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  var _step = _Step.hello;
  _Topic? _topic;
  Zine? _zine;
  int _laid = 0;
  int _run = 0; // a cancelled layout is an older run

  bool get _still => MediaQuery.of(context).disableAnimations;

  void _go(_Step s) => setState(() => _step = s);

  void _back() {
    switch (_step) {
      case _Step.hello || _Step.ready:
        break;
      case _Step.laying:
        _cancel();
      default:
        _go(_Step.values[_step.index - 1]);
    }
  }

  Zine _blank(String title) => createZine(CreateZineOptions(format: ZineFormat.mini, pageCount: 8, paper: defaultPaper, name: title));

  Future<void> _choose() async {
    final photos = await pickDraftPhotos(context, ref);
    if (photos == null || !mounted) return;
    await _lay(draftFromPhotos(_blank(_topic!.title).copyWith(id: photos.zineId), photos.ids), photos: photos);
  }

  /// No photos at hand: the poetry starter for words, Staple's own otherwise.
  Future<void> _borrow() => _lay(_topic == _Topic.words
      ? startWith(_blank(_topic!.title), starters.firstWhere((s) => s.id == 'poetry'))
      : draftFromPhotos(_blank('Small things on my street'), borrowedPhotos));

  Future<void> _lay(Zine zine, {DraftPhotos? photos}) async {
    final run = ++_run;
    final services = ref.read(appServicesProvider);
    setState(() {
      _zine = zine;
      _laid = 0;
      _step = _Step.laying;
    });
    await services.previews.load(imageIdsOf(zine));
    // The pages land one by one, so it is clear what is being made.
    for (var n = 1; n <= zine.pageCount; n++) {
      await Future<void>.delayed(Duration(milliseconds: _still ? 40 : 220));
      if (!mounted || run != _run) {
        await photos?.discard(services);
        return;
      }
      setState(() => _laid = n);
    }
    final kept = await keepArt(zine, images: services.images, importer: services.importer);
    if (!mounted || run != _run) return services.repo.delete(kept.id);
    await ref.read(libraryProvider.notifier).add(kept);
    if (!mounted) return;
    setState(() {
      _zine = kept;
      _step = _Step.ready;
    });
  }

  void _cancel() {
    _run++;
    _go(_Step.photos);
  }

  Future<void> _flip() async {
    final id = _zine!.id;
    final nav = Navigator.of(context);
    widget.onDone(id);
    await openPreview(nav.context, id);
  }

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _step == _Step.hello || _step == _Step.ready,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          body: ZmBackground(
            child: SafeArea(
              bottom: false,
              child: switch (_step) {
                _Step.hello => _hello(),
                _Step.laying => _laying(),
                _Step.ready => _ready(),
                _ => _chat(),
              },
            ),
          ),
        ),
      );

  Widget _foot(List<Widget> children) => Padding(
        padding: EdgeInsets.fromLTRB(18, 10, 18, 14 + MediaQuery.paddingOf(context).bottom),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _hello() {
    final previews = ref.read(appServicesProvider).previews;
    // Staple's zine, so the first screen shows what comes out.
    final hero = draftFromPhotos(_blank('Small things on my street'), borrowedPhotos);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 6, 10, 0),
        child: Row(children: [
          const Expanded(child: Align(alignment: Alignment.centerLeft, child: ZmLogo())),
          LinkButton(label: 'Skip', color: Zm.onMat, onPressed: () => widget.onDone(null)),
        ]),
      ),
      Expanded(
        child: Center(
          child: LayoutBuilder(builder: (context, box) {
            final h = math.min(box.maxHeight * 0.8, 330.0);
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.001)
                ..rotateX(-0.2)
                ..rotateY(0.3)
                ..rotateZ(-0.06),
              child: SizedBox(width: h / math.sqrt2, height: h, child: ZineObject(zine: hero, previews: previews)),
            );
          }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Make a zine from your photos', style: zmBig.copyWith(fontSize: 44, height: 0.95)),
          const SizedBox(height: 12),
          Text('Pick photos, print one sheet, fold. It stays on your phone and works offline.', style: zmNote.copyWith(fontSize: 18)),
        ]),
      ),
      _foot([ZmButton(key: const Key('welcome-start'), label: 'Start', wide: true, onPressed: () => _go(_Step.topic))]),
    ]);
  }

  Widget _chat() {
    final (bubbles, label, answers, action) = switch (_step) {
      _Step.topic => (
          [('Hi, I am Staple. I hold zines together.', false), ('What do you want to make first?', false)],
          'Pick one',
          [
            for (final t in _Topic.values)
              _Reply(
                label: t.label,
                selected: t == _topic,
                onTap: () {
                  _topic = t;
                  _go(_Step.look);
                },
              ),
          ],
          null,
        ),
      _Step.look => (
          [(_topic!.label, true), ('Good pick. How should the app look?', false), ('You can change this any time.', false)],
          'Pick one',
          [
            ThemePicker(
              onPick: (p) async {
                await setTheme(ref.read(appServicesProvider).repo, p);
                if (mounted) setState(() {});
              },
            ),
          ],
          ZmButton(key: const Key('welcome-next'), label: 'Next', wide: true, onPressed: () => _go(_Step.photos)),
        ),
      _ => (
          [('Last one. Give me up to 8 photos and I will lay them out.', false), ('No photos yet? Borrow mine.', false)],
          'Your photos stay on this phone',
          [
            ZmButton(label: 'Choose photos', wide: true, onPressed: _choose),
            ZmButton(key: const Key('welcome-borrow'), label: 'Use sample photos', kind: ZmButtonKind.secondary, wide: true, onPressed: _borrow),
          ],
          null,
        ),
    };
    return Column(children: [
      ZmHeader(title: 'Staple', sub: 'Your zine helper', onBack: _back, actions: [
        Padding(padding: const EdgeInsets.only(right: 12), child: Text('${_step.index} of 3', style: zmSub)),
      ]),
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 18), children: [
          const Align(alignment: Alignment.centerLeft, child: StapleFace(size: 52)),
          for (final (text, mine) in bubbles)
            Align(
              alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 300),
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: mine ? BoxDecoration(color: Zm.action) : Zm.panelBox(),
                child: Text(text, style: zmBody.copyWith(fontSize: 18, color: mine ? Zm.onAction : Zm.text)),
              ),
            ),
        ]),
      ),
      ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
        child: DecoratedBox(
          decoration: Zm.panelBox(),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(18, 18, 18, 14 + (action == null ? MediaQuery.paddingOf(context).bottom : 0)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(label, style: zmLabel),
                  for (final a in answers) Padding(padding: const EdgeInsets.only(top: 10), child: a),
                ]),
              ),
            ),
            // Stays in view however long the answers are.
            if (action != null) ZmBar(child: action),
          ]),
        ),
      ),
    ]);
  }

  Widget _laying() {
    final z = _zine!;
    final s = zinePageSize(z);
    final previews = ref.read(appServicesProvider).previews;
    return Column(children: [
      ZmHeader(title: 'Laying out', sub: '8 pages, one sheet', onBack: _cancel),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 11,
              childAspectRatio: s.widthMm / s.heightMm,
              children: [
                for (var p = 1; p <= z.pageCount; p++)
                  p <= _laid
                      ? PageCanvas(zine: z, page: p, previews: previews)
                      : CustomPaint(foregroundPainter: DashedBorder(Zm.matPale.withValues(alpha: 0.6), width: 2)),
              ],
            ),
            const SizedBox(height: 28),
            Text('Putting photos on pages', style: zmBig.copyWith(fontSize: 34)),
            const SizedBox(height: 10),
            Text('One photo each. The first one goes on the cover.', style: zmNote.copyWith(fontSize: 18)),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: _laid / z.pageCount,
              minHeight: 14,
              color: Zm.action,
              backgroundColor: Zm.matPale.withValues(alpha: 0.3),
              semanticsLabel: 'Laying out',
            ),
          ]),
        ),
      ),
      _foot([ZmButton(label: 'Cancel', kind: ZmButtonKind.onDesk, wide: true, onPressed: _cancel)]),
    ]);
  }

  Widget _ready() {
    final z = _zine!;
    final previews = ref.read(appServicesProvider).previews;
    return Column(children: [
      const Padding(padding: EdgeInsets.fromLTRB(24, 14, 24, 0), child: Align(alignment: Alignment.centerLeft, child: ZmLogo())),
      Expanded(
        child: Center(
          child: LayoutBuilder(builder: (context, box) {
            final h = math.min(box.maxHeight * 0.84, 380.0);
            return SizedBox(
              width: h / math.sqrt2,
              height: h,
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(child: ZineObject(zine: z, previews: previews)),
                const Positioned(right: -26, top: -18, child: WowStamp()),
              ]),
            );
          }),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
        child: Column(children: [
          Text('${z.name} is ready', textAlign: TextAlign.center, style: zmBig.copyWith(fontSize: 32)),
          const SizedBox(height: 6),
          Text('8 pages, one sheet, one cut. Ready to flip through.', textAlign: TextAlign.center, style: zmNote),
        ]),
      ),
      _foot([
        ZmButton(key: const Key('welcome-flip'), label: 'Flip through it', wide: true, onPressed: _flip),
        const SizedBox(height: 10),
        ZmButton(label: 'Go to my zines', kind: ZmButtonKind.onDesk, wide: true, onPressed: () => widget.onDone(z.id)),
      ]),
    ]);
  }
}

class _Reply extends StatelessWidget {
  const _Reply({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: DecoratedBox(
          decoration: optionBox(selected, filled: true),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 54),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(label, style: zmItemTitle.copyWith(fontSize: 18, color: selected ? Zm.onSolid : Zm.text)),
              ),
            ),
          ),
        ),
      );
}

/// Staple: a staple with a face.
class StapleFace extends StatelessWidget {
  const StapleFace({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(dimension: size, child: CustomPaint(painter: _StaplePainter(Zm.action, Zm.onAction)));
}

class _StaplePainter extends CustomPainter {
  const _StaplePainter(this.skin, this.ink);
  final Color skin, ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64);
    canvas.drawRect(const Rect.fromLTWH(4, 4, 56, 56), Paint()..color = skin);
    Paint line(double w) => Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    canvas.drawPath(
        Path()
          ..moveTo(14, 48)
          ..lineTo(14, 22)
          ..lineTo(50, 22)
          ..lineTo(50, 48),
        line(6));
    canvas
      ..drawLine(const Offset(24, 33), const Offset(24, 38), line(3))
      ..drawLine(const Offset(40, 33), const Offset(40, 38), line(3));
    canvas.drawPath(
        Path()
          ..moveTo(27, 44)
          ..cubicTo(30, 47, 34, 47, 37, 44),
        line(3));
  }

  @override
  bool shouldRepaint(_StaplePainter old) => old.skin != skin || old.ink != ink;
}

/// A stamp for a finished zine.
class WowStamp extends StatelessWidget {
  const WowStamp({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Transform.rotate(
          angle: 0.157,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Zm.lemon, border: Border.all(color: Zm.onLemon, width: 2)),
            child: Text('WOW', style: zmBig.copyWith(fontSize: 26, color: Zm.onLemon)),
          ),
        ),
      );
}
