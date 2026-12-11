// Home / Library: a 3D carousel of the user's zines (ported from the demo's
// ui/home.js and zine3d.js, with Transform widgets per D4b).

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../routing/routes.dart';
import '../../account/widgets/account_sheets.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../tour/tour.dart';
import '../../fold/widgets/fold_tutorial_screen.dart' show TutorialHost;
import 'zine_object.dart';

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
  bool _searchOpen = false;
  final _search = TextEditingController();
  List<String> _lastIds = const [];

  @override
  void dispose() {
    Tour.instance.removeListener(_onTour);
    _warmTimer?.cancel();
    _pages?.dispose();
    _search.dispose();
    super.dispose();
  }

  /// Which zine starts in the centre: the one asked for, else the most
  /// recently edited, else the middle sample on a first visit.
  int _startIndex(List<Zine> items) {
    final want = _focusId;
    if (want != null) {
      final i = items.indexWhere((z) => z.id == want);
      if (i >= 0) return i;
    }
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

  void _goTo(int i, int count) {
    final c = _pages;
    if (c == null || !c.hasClients || count == 0) return;
    c.animateToPage(i.clamp(0, count - 1), duration: const Duration(milliseconds: 320), curve: Zm.ease);
  }

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    return Scaffold(
      body: ZmBackground(
        child: SafeArea(
          child: lib.when(
            loading: () => const _Boot(),
            error: (e, _) => Center(child: Text('Couldn’t open your zines: $e', style: zmSub)),
            data: (state) => _body(state),
          ),
        ),
      ),
    );
  }

  bool _warmed = false;
  Timer? _warmTimer;

  void _onTour() => setState(() {
        // The tour opens on its own two samples, with Soft Geometry centred.
        final id = Tour.instance.focusId;
        if (id != null) {
          _focusId = id;
          _lastIds = const [];
        }
      });

  @override
  void initState() {
    super.initState();
    Tour.instance.addListener(_onTour);
  }

  Widget _body(LibraryState state) {
    if (state.firstRun) Tour.instance.autoStart();
    if (!_warmed && TutorialHost.available) {
      _warmed = true;
      // Load the fold tutorial's WebView in the background once the library
      // is up, so opening it later is quick.
      _warmTimer = Timer(const Duration(seconds: 2), TutorialHost.instance.warmUp);
    }
    final items = [for (final z in state.filtered) if (z.id != Tour.instance.hiddenId) z];
    final ids = [for (final z in items) z.id];
    if (_pages == null || ids.join(',') != _lastIds.join(',')) {
      // The list changed (new, deleted, search): keep the centred zine if we can.
      final keep = _focusId ?? (_center < _lastIds.length ? _lastIds[_center] : null);
      _focusId = keep;
      final start = items.isEmpty ? 0 : _startIndex(items);
      _focusId = null;
      _lastIds = ids;
      _center = start;
      _pages?.dispose();
      _pages = PageController(initialPage: start, viewportFraction: 0.5);
    }
    final current = items.isEmpty ? null : items[_center.clamp(0, items.length - 1)];
    return Column(children: [
      _topBar(state),
      if (state.zines.isNotEmpty) _title(current, items.isEmpty),
      Expanded(child: TourTarget(id: 'library', child: items.isEmpty ? _empty(state.zines.isNotEmpty) : _carousel(items))),
      _actions(current),
      Padding(
        padding: EdgeInsets.fromLTRB(16, 6, 16, _short ? 8 : 14),
        child: const PrivacyLine('Your photos stay on this device. Nothing is uploaded.'),
      ),
    ]);
  }

  Widget _topBar(LibraryState state) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Row(children: [
          if (!_searchOpen) ...[
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(color: Color(0xFFDDDBE7), shape: BoxShape.circle),
              child: const Center(child: ZmIcon('logo', color: Zm.ink)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(app.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 17, color: Zm.onBg)),
            ),
            ZmIconButton(icon: 'search', label: 'Search', onPressed: () => setState(() => _searchOpen = true)),
          ] else
            Expanded(
              child: Container(
                height: 44,
                padding: const EdgeInsets.only(left: 14),
                decoration: BoxDecoration(
                  color: Zm.glass,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Zm.glassLine),
                ),
                child: Row(children: [
                  const ZmIcon('search', size: 18, color: Zm.onBg),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _search,
                      autofocus: true,
                      onChanged: (v) => ref.read(libraryProvider.notifier).setSearch(v),
                      style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 16, color: Zm.onBg),
                      cursorColor: Zm.onBg,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        hintText: 'Search your zines',
                        hintStyle: TextStyle(color: Zm.onBg2),
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close search',
                    onPressed: () {
                      _search.clear();
                      ref.read(libraryProvider.notifier).setSearch('');
                      setState(() => _searchOpen = false);
                    },
                    icon: const ZmIcon('close', color: Zm.onBg),
                  ),
                ]),
              ),
            ),
          const SizedBox(width: 10),
          AccountButton(signedIn: state.accountEmail != null, onPressed: () => openAccount(context, ref)),
          const SizedBox(width: 8),
          ZmIconButton(icon: 'menu', label: 'Menu', onPressed: () => openMenu(context, ref, onSamplesAdded: focus)),
        ]),
      );

  Widget _title(Zine? z, bool noMatch) => Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Column(key: ValueKey(z?.id ?? noMatch), children: [
              Text(
                z?.name ?? 'No matches',
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: _short ? 26 : 30, height: 1.1, color: Zm.onBg),
              ),
              const SizedBox(height: 6),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const ZmIcon('pages', size: 16, color: Zm.onBg2),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(z == null ? 'Try another word' : '${z.pageCount} pages · ${formatLabelOf(z)}',
                      style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 14, color: Zm.onBg2)),
                ),
                if (z?.sample == true) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                    decoration: BoxDecoration(
                      color: Zm.glass,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Zm.glassLine),
                    ),
                    child: const Text('Sample', style: TextStyle(fontFamily: Zm.font, fontSize: 12, fontWeight: FontWeight.w700, color: Zm.onBg)),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      );

  Widget _empty(bool hasAny) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: hasAny
              ? const Text('No zines match that search.', style: zmNote)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 120,
                    height: 160,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Zm.glassLine, width: 2),
                      color: Zm.glass,
                    ),
                    child: const Center(child: ZmIcon('plus', size: 28, color: Zm.onBg)),
                  ),
                  const SizedBox(height: 16),
                  const Text('No zines yet', style: zmH2),
                  const SizedBox(height: 6),
                  const Text('Pick a format, add photos and a few words, then print and fold.', textAlign: TextAlign.center, style: zmNote),
                  const SizedBox(height: 14),
                  ZmButton(label: 'Make a zine', icon: 'plus', kind: ZmButtonKind.light, onPressed: () => openNewZine(context, ref)),
                ]),
        ),
      );

  /// x offset for an item d slots from the centre: near ones a full slot
  /// apart, far ones closer together (the demo's offsetX).
  double _offsetX(double d) {
    final a = d.abs();
    final s = d.sign;
    final near = _slotW;
    final far = _slotW * 0.86;
    return s * (a <= 1 ? a * near : near + (a - 1) * far);
  }

  Widget _carousel(List<Zine> items) {
    final previews = ref.read(appServicesProvider).previews;
    return LayoutBuilder(builder: (context, box) {
      // Never taller than the carousel itself (landscape phones were cut off
      // at the 180 px floor, #68); same rule as the web home.
      final cardH = math.min(math.max(180.0, math.min(math.min(box.maxHeight * 0.8, 460.0), box.maxWidth * 1.05)), box.maxHeight * 0.88);
      _slotW = (cardH * 0.707 * 1.06).roundToDouble();
      final fraction = (_slotW / box.maxWidth).clamp(0.2, 1.0);
      if ((_pages!.viewportFraction - fraction).abs() > 0.001) {
        final old = _pages!;
        _pages = PageController(initialPage: _center, viewportFraction: fraction);
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
      final controller = _pages!;
      return Stack(children: [
        // The scroller takes the swipes and taps; the covers draw over it
        // but let touches through.
        PageView.builder(
          key: const Key('carousel'),
          controller: controller,
          itemCount: items.length,
          onPageChanged: (i) => setState(() => _center = i),
          itemBuilder: (context, i) => Semantics(
            label: '${items[i].name}, ${items[i].pageCount} pages. Opens the 3D preview.',
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => i == _center ? openPreview(context, items[i].id) : _goTo(i, items.length),
            ),
          ),
        ),
        IgnorePointer(
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final double pos = controller.hasClients && controller.position.haveDimensions
                  ? controller.page ?? _center.toDouble()
                  : _center.toDouble();
              final order = [for (var i = 0; i < items.length; i++) i]
                ..sort((a, b) => (b - pos).abs().compareTo((a - pos).abs()));
              return Stack(children: [
                for (final i in order)
                  if ((i - pos).abs() <= 3.6) _positioned(items[i], i.toDouble() - pos, cardH, box, previews),
              ]);
            },
          ),
        ),
        // An edit button on each zine card, moving with it (#79).
        AnimatedBuilder(
          animation: controller,
          builder: (context, _) {
            final double pos = controller.hasClients && controller.position.haveDimensions
                ? controller.page ?? _center.toDouble()
                : _center.toDouble();
            return Stack(children: [
              for (var i = 0; i < items.length; i++)
                if ((i - pos).abs() <= 1.6) _editButton(items[i], i, i.toDouble() - pos, cardH, box),
            ]);
          },
        ),
      ]);
    });
  }

  /// The card's transform d slots from the centre (shared by cover and button).
  Matrix4 _cardMatrix(double d) {
    final a = d.abs();
    final scale = 1 - 0.14 * math.min(a, 2.5);
    final ry = (MediaQuery.of(context).disableAnimations ? 0 : math.max(-2.0, math.min(2.0, -d)) * 9) * math.pi / 180;
    return Matrix4.identity()
      ..setEntry(3, 2, 0.0008)
      ..translateByDouble(_offsetX(d), 0, 0, 1)
      ..rotateY(ry)
      ..scaleByDouble(scale, scale, 1, 1);
  }

  Widget _editButton(Zine zine, int i, double d, double cardH, BoxConstraints box) {
    final size = zinePageSize(zine);
    final w = (cardH * (size.widthMm / size.heightMm)).roundToDouble();
    final centre = i == _center;
    return Positioned(
      left: box.maxWidth / 2 - w / 2,
      bottom: box.maxHeight * 0.09,
      width: w,
      height: cardH,
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: _cardMatrix(d),
        child: Align(
          alignment: Alignment.topRight,
          child: Opacity(
            opacity: (1 - d.abs() * 0.5).clamp(0.0, 1.0),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Semantics(
                button: true,
                label: 'Edit ${zine.name}',
                excludeSemantics: true,
                child: GestureDetector(
                  key: centre ? const Key('edit-centre') : Key('edit-${zine.id}'),
                  onTap: () => openEditor(context, zine.id),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(color: Color(0x8C23222B), shape: BoxShape.circle),
                    child: const Center(child: ZmIcon('sliders', size: 20, color: Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _positioned(Zine zine, double d, double cardH, BoxConstraints box, PreviewCache previewCache) {
    final a = d.abs();
    final size = zinePageSize(zine);
    final w = (cardH * (size.widthMm / size.heightMm)).roundToDouble();
    final opacity = a > 2.6 ? math.max(0.0, 1 - (a - 2.6)) : 1.0;
    final m = _cardMatrix(d);
    return Positioned(
      left: box.maxWidth / 2 - w / 2,
      bottom: box.maxHeight * 0.09,
      width: w,
      height: cardH,
      child: Opacity(
        opacity: opacity,
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: m,
          child: ZineObject(zine: zine, previews: previewCache, dim: math.min(a, 2) * 0.14),
        ),
      ),
    );
  }

  /// Short screens (landscape phones): the web's `max-height: 640px` rules.
  bool get _short => MediaQuery.sizeOf(context).height < 640;

  Widget _actions(Zine? current) {
    Widget action(String icon, String label, VoidCallback? onTap) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            RoundFab(icon: icon, label: label, onPressed: onTap),
            if (!_short) const SizedBox(height: 6),
            if (!_short) ExcludeSemantics(
              child: Text(label, style: const TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 12, color: Zm.onBg2)),
            ),
          ]),
        );
    final z = current;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        action('more', 'More', z == null ? null : () => openMore(context, ref, z, onFocus: focus)),
        action('share', 'Export', z == null ? null : () => openExport(context, z.id)),
        action('trash', 'Delete', z == null ? null : () => deleteZineFlow(context, ref, z)),
        TourTarget(id: 'new', child: action('plus', 'New', () => openNewZine(context, ref))),
      ]),
    );
  }
}

class _Boot extends StatelessWidget {
  const _Boot();

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(width: 28, height: 28, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
          SizedBox(height: 14),
          Text('Opening your zines…', style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, color: Zm.onBg2)),
        ]),
      );
}
