// Home: the person's zines on the mat (Penpot page 16). Big covers in a 3D
// carousel, or a grid with All, Drafts and Printed. The last cover is a blank
// sheet that starts a new zine.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/whats_new.dart';
import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';
import '../../core/tips.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../fold/widgets/fold_tutorial_screen.dart' show TutorialHost;
import '../../new_zine/widgets/draft_screen.dart' show pickDraftPhotos;
import '../../welcome/widgets/welcome_screen.dart';
import 'zine_object.dart';

const gridMetaKey = 'homeGrid';

/// Null stands for All.
const _filters = <ZineTag?>[null, ZineTag.draft, ZineTag.printed];

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  PageController? _pages;
  double _slotW = 200;
  int _center = 0;
  String? _focusId;
  List<String> _lastIds = const [];
  bool _grid = false;
  ZineTag? _filter;
  bool _warmed = false;
  bool _welcomed = false;
  bool _newsAsked = false;
  bool _newsDone = false; // the first tip waits for it, so they never overlap
  Timer? _warmTimer;

  @override
  void initState() {
    super.initState();
    ref.read(appServicesProvider).repo.getMeta(gridMetaKey).then((v) {
      if (mounted && v == true) setState(() => _grid = true);
    });
  }

  @override
  void dispose() {
    _warmTimer?.cancel();
    _pages?.dispose();
    super.dispose();
  }

  /// Which zine starts in front: the one asked for, else the most recently
  /// edited, else the middle sample on a first visit.
  int _startIndex(List<Zine> items) {
    final i = items.indexWhere((z) => z.id == _focusId);
    if (i >= 0) return i;
    if (items.every((z) => z.sample == true)) return items.length ~/ 2;
    var best = 0;
    for (var i = 0; i < items.length; i++) {
      if (items[i].updatedAt > items[best].updatedAt) best = i;
    }
    return best;
  }

  void focus(String id) => setState(() {
        _focusId = id;
        _lastIds = const []; // rebuild the controller at that zine
      });

  void _goTo(int i) {
    final c = _pages;
    if (c == null || !c.hasClients) return;
    if (MediaQuery.of(context).disableAnimations) return c.jumpToPage(i);
    c.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Zm.ease);
  }

  void _setGrid(bool on) {
    setState(() {
      _grid = on;
      if (!on && _center < _lastIds.length) _focusId = _lastIds[_center];
      _lastIds = const [];
    });
    ref.read(appServicesProvider).repo.setMeta(gridMetaKey, on);
  }

  /// What's new, once after an update.
  Future<void> _tellNews(bool firstRun) async {
    final news = await takeNews(ref.read(appServicesProvider).repo, firstRun: firstRun);
    if (!mounted) return;
    if (news.isNotEmpty) await openWhatsNew(context, news);
    if (mounted) setState(() => _newsDone = true);
  }

  Future<void> _search() async {
    final id = await openSearch(context);
    if (id == null || !mounted) return;
    focus(id);
    unawaited(openPreview(context, id));
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    return lib.when(
      loading: () => const Scaffold(body: ZmBackground(child: _Boot())),
      error: (e, _) => Scaffold(body: ZmBackground(child: Center(child: Text('Couldn’t open your zines: $e', style: zmNote)))),
      data: (state) {
        if (!_newsAsked) {
          _newsAsked = true;
          WidgetsBinding.instance.addPostFrameCallback((_) => _tellNews(state.firstRun));
        }
        if (state.firstRun && !_welcomed) {
          return WelcomeScreen(onDone: (id) {
            setState(() => _welcomed = true);
            if (id != null) focus(id);
          });
        }
        return _home(state);
      },
    );
  }

  Widget _home(LibraryState state) {
    if (!_warmed && TutorialHost.available) {
      _warmed = true;
      // Load the fold tutorial's WebView in the background once the library
      // is up, so opening it later is quick.
      _warmTimer = Timer(const Duration(seconds: 2), TutorialHost.instance.warmUp);
    }
    final items = state.zines;
    final ids = [for (final z in items) z.id];
    if (_pages == null || ids.join(',') != _lastIds.join(',')) {
      // The list changed (new, deleted): keep the zine in front if we can.
      _focusId ??= _center < _lastIds.length ? _lastIds[_center] : null;
      final start = items.isEmpty ? 0 : _startIndex(items);
      _focusId = null;
      _lastIds = ids;
      _center = start;
      final old = _pages;
      if (old != null) WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      _pages = PageController(initialPage: start, viewportFraction: old?.viewportFraction ?? 0.5);
    }
    final empty = items.isEmpty;
    return Scaffold(
      body: ZmBackground(
        child: TipHost(
          tip: Tip.home,
          enabled: !empty && _newsDone,
          child: SafeArea(
            child: LayoutBuilder(builder: (context, box) {
              final low = box.maxHeight < 520;
              return Column(children: [
                _topBar(empty: empty),
                if (empty) ...[
                  Expanded(child: _nothing()),
                  _emptyActions(),
                ] else if (_grid) ...[
                  Expanded(child: _gridView(state)),
                  _footer(),
                ] else if (low)
                  // A phone on its side: covers on the left, words on the right.
                  Expanded(
                    child: Row(children: [
                      Expanded(child: _carousel(state)),
                      SizedBox(
                        width: box.maxWidth * 0.46,
                        child: Center(child: SingleChildScrollView(child: Column(children: [_caption(state), _footer()]))),
                      ),
                    ]),
                  )
                else ...[
                  Expanded(child: _carousel(state)),
                  _caption(state),
                  _footer(),
                ],
              ]);
            }),
          ),
        ),
      ),
    );
  }

  Widget _topBar({required bool empty}) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
        child: Row(children: [
          const Expanded(child: Align(alignment: Alignment.centerLeft, child: ZmLogo())),
          if (!empty)
            ZmIconButton(icon: _grid ? 'covers' : 'tiles', label: _grid ? 'Show big covers' : 'Show as a grid', onPressed: () => _setGrid(!_grid)),
          ZmIconButton(icon: 'menu', label: 'Menu', onPressed: () => openMenu(context, ref, onSamplesAdded: focus)),
        ]),
      );

  Widget _footer() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        child: Row(children: [
          RoundFab(icon: 'search', label: 'Search your zines', onPressed: _search),
          const SizedBox(width: 10),
          Expanded(child: ZmButton(key: const Key('new-zine'), label: 'New zine', wide: true, onPressed: () => openNew(context))),
        ]),
      );

  // ---------------------------------------------------------------- nothing yet

  Widget _nothing() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            CustomPaint(
              foregroundPainter: DashedBorder(Zm.matPale.withValues(alpha: 0.6)),
              child: SizedBox(
                width: 236,
                height: 334,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const StapleFace(size: 84),
                    const SizedBox(height: 16),
                    Text('Nothing on the mat. Suspiciously tidy.', textAlign: TextAlign.center, style: zmBig.copyWith(fontSize: 24, height: 1.1)),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Eight photos are enough for a zine.', textAlign: TextAlign.center, style: zmNote.copyWith(fontSize: 18)),
          ]),
        ),
      );

  Widget _emptyActions() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ZmButton(
            label: 'Make one from my photos',
            wide: true,
            onPressed: () async {
              final photos = await pickDraftPhotos(context, ref);
              if (photos != null && mounted) unawaited(openDraft(context, photos));
            },
          ),
          const SizedBox(height: 10),
          ZmButton(label: 'Other ways to start', kind: ZmButtonKind.onDesk, wide: true, onPressed: () => openNew(context)),
        ]),
      );

  // ---------------------------------------------------------------- big covers

  /// The zine in front, or null when the blank sheet is.
  Zine? _front(LibraryState state) => _center < state.zines.length ? state.zines[_center] : null;

  Widget _caption(LibraryState state) {
    final z = _front(state);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
        child: AnimatedSwitcher(
          duration: MediaQuery.of(context).disableAnimations ? Duration.zero : const Duration(milliseconds: 200),
          child: Column(key: ValueKey(z?.id ?? 'new'), children: [
            Text(z?.name ?? 'New zine', textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: zmBig),
            const SizedBox(height: 6),
            Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
              if (z != null) ZmTag(state.tagOf(z).label),
              Text(z == null ? 'From your photos, a starter or empty pages' : zineSummary(z), textAlign: TextAlign.center, style: zmNote),
            ]),
            const SizedBox(height: 8),
            // Keeps its height on the blank sheet, so the covers don't jump.
            Visibility.maintain(
              visible: z != null,
              child: Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
                ZmPill(key: const Key('edit-centre'), icon: 'edit', label: 'Edit', onPressed: z == null ? null : () => openEditor(context, z.id)),
                ZmPill(icon: 'print', label: 'Print', tooltip: 'Print or share', onPressed: z == null ? null : () => openPrintCheck(context, z.id)),
                ZmPill(icon: 'fold', label: 'Fold', tooltip: 'How to fold', onPressed: z == null ? null : () => openFoldHelp(context, z)),
                ZmPill(icon: 'more', label: 'More', onPressed: z == null ? null : () => openMore(context, ref, z, onFocus: focus)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  /// x offset for an item d slots from the centre: near ones a full slot
  /// apart, far ones closer together.
  double _offsetX(double d) {
    final a = d.abs();
    final far = _slotW * 0.86;
    return d.sign * (a <= 1 ? a * _slotW : _slotW + (a - 1) * far);
  }

  Widget _carousel(LibraryState state) {
    final items = state.zines;
    final previews = ref.read(appServicesProvider).previews;
    return LayoutBuilder(builder: (context, box) {
      // Never taller than the carousel itself (landscape phones, #68).
      final cardH = math.min(math.max(180.0, math.min(math.min(box.maxHeight * 0.84, 460.0), box.maxWidth * 1.05)), box.maxHeight * 0.88);
      _slotW = (cardH * 0.707 * 1.06).roundToDouble();
      final fraction = (_slotW / box.maxWidth).clamp(0.2, 1.0);
      if ((_pages!.viewportFraction - fraction).abs() > 0.001) {
        final old = _pages!;
        _pages = PageController(initialPage: _center, viewportFraction: fraction);
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      final controller = _pages!;
      final count = items.length + 1;
      // Not clipped: the zines' shadows run on past the bottom (#91).
      return Stack(clipBehavior: Clip.none, children: [
        // The scroller takes the swipes and taps; the covers draw over it
        // but let touches through.
        PageView.builder(
          key: const Key('carousel'),
          controller: controller,
          itemCount: count,
          onPageChanged: (i) => setState(() => _center = i),
          itemBuilder: (context, i) => Semantics(
            label: i == items.length ? 'Start a new zine' : '${i == _center ? 'Open' : 'Show'} ${items[i].name}, ${zineSummary(items[i])}',
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => i != _center
                  ? _goTo(i)
                  : i == items.length
                      ? openNew(context)
                      : openPreview(context, items[i].id),
            ),
          ),
        ),
        IgnorePointer(
          child: ExcludeSemantics(
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) {
                final double pos = controller.hasClients && controller.position.haveDimensions
                    ? controller.page ?? _center.toDouble()
                    : _center.toDouble();
                final order = [for (var i = 0; i < count; i++) i]..sort((a, b) => (b - pos).abs().compareTo((a - pos).abs()));
                return Stack(clipBehavior: Clip.none, children: [
                  for (final i in order)
                    if ((i - pos).abs() <= 3.6) _card(i < items.length ? items[i] : null, state, i - pos, cardH, box, previews),
                ]);
              },
            ),
          ),
        ),
      ]);
    });
  }

  Widget _card(Zine? zine, LibraryState state, double d, double cardH, BoxConstraints box, PreviewCache previews) {
    final a = d.abs();
    final still = MediaQuery.of(context).disableAnimations;
    var ratio = 1 / math.sqrt2;
    if (zine != null) {
      final size = zinePageSize(zine);
      ratio = size.widthMm / size.heightMm;
    }
    final w = (cardH * ratio).roundToDouble();
    final scale = 1 - 0.14 * math.min(a, 2.5);
    final turn = still ? 0.0 : -d.clamp(-2.0, 2.0) * 9 * math.pi / 180;
    return Positioned(
      left: box.maxWidth / 2 - w / 2,
      bottom: box.maxHeight * 0.08,
      width: w,
      height: cardH,
      child: Opacity(
        opacity: a > 2.6 ? math.max(0, 1 - (a - 2.6)) : 1,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0008)
            ..translateByDouble(_offsetX(d), 0, 0, 1)
            ..rotateY(turn)
            ..scaleByDouble(scale, scale, 1, 1),
          child: zine == null
              ? const _BlankSheet()
              : ZineObject(zine: zine, previews: previews, photoId: state.shelfPhotos[zine.id], dim: math.min(a, 2) * 0.14),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- grid

  Widget _gridView(LibraryState state) {
    final shown = [
      for (final z in state.zines.reversed)
        if (_filter == null || state.tagOf(z) == _filter) z,
    ];
    return LayoutBuilder(builder: (context, box) {
      final perRow = math.max(2, box.maxWidth ~/ 220);
      return ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 18), children: [
        Text('Your zines', style: zmBig),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in _filters)
            ZmChip(
              label: switch (f) { null => 'All', ZineTag.draft => 'Drafts', _ => f.label },
              selected: f == _filter,
              onMat: true,
              onPressed: () => setState(() => _filter = f),
            ),
        ]),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 26),
            child: Text(
              _filter == ZineTag.printed ? 'Nothing printed yet. That changes with one sheet of paper.' : 'No drafts. Everything here is printed or a sample.',
              style: zmNote.copyWith(fontSize: 18),
            ),
          ),
        const SizedBox(height: 20),
        for (var i = 0; i < shown.length; i += perRow)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var j = i; j < i + perRow; j++) ...[
                if (j > i) const SizedBox(width: 16),
                Expanded(child: j < shown.length ? _tile(shown[j], state) : const SizedBox()),
              ],
            ]),
          ),
      ]);
    });
  }

  Widget _tile(Zine z, LibraryState state) {
    final size = zinePageSize(z);
    final previews = ref.read(appServicesProvider).previews;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(
        button: true,
        label: 'Open ${z.name}, ${zineSummary(z)}, ${state.tagOf(z).label}',
        excludeSemantics: true,
        onTap: () => openPreview(context, z.id),
        child: GestureDetector(
          onTap: () => openPreview(context, z.id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: AspectRatio(
              aspectRatio: size.widthMm / size.heightMm,
              child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: [
                ZineObject(zine: z, previews: previews, photoId: state.shelfPhotos[z.id]),
                Positioned(left: 12, top: 8, child: ZmTag(state.tagOf(z).label)),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(z.name, style: zmTitle.copyWith(fontSize: 18)),
            Text(zineSummary(z), style: zmSub),
          ]),
        ),
        ZmIconButton(icon: 'more', label: 'More for ${z.name}', onPressed: () => openMore(context, ref, z)),
      ]),
    ]);
  }
}

/// The blank sheet at the end of the covers.
class _BlankSheet extends StatelessWidget {
  const _BlankSheet();

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: DashedBorder(Zm.matPale.withValues(alpha: 0.7)),
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ZmIcon('plus', size: 44, color: Zm.onMat),
            const SizedBox(height: 12),
            Text('Start a new one', textAlign: TextAlign.center, style: zmTitle),
          ]),
        ),
      );
}

/// A dashed outline, for places where a sheet could lie.
class DashedBorder extends CustomPainter {
  const DashedBorder(this.color, {this.width = 2.5});
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = width;
    void side(Offset a, Offset b) {
      final length = (b - a).distance, dir = (b - a) / length;
      for (var d = 0.0; d < length; d += 14) {
        canvas.drawLine(a + dir * d, a + dir * math.min(d + 8, length), p);
      }
    }

    final r = (Offset.zero & size).deflate(width / 2);
    side(r.topLeft, r.topRight);
    side(r.topRight, r.bottomRight);
    side(r.bottomRight, r.bottomLeft);
    side(r.bottomLeft, r.topLeft);
  }

  @override
  bool shouldRepaint(DashedBorder old) => old.color != color || old.width != width;
}

class _Boot extends StatelessWidget {
  const _Boot();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: Zm.onMat, strokeWidth: 3)),
          const SizedBox(height: 14),
          Text('Opening your zines', style: zmNote),
        ]),
      );
}
