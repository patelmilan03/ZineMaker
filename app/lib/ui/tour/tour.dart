// The first-run tour (D19): a spotlight over the real screens, 17 steps from
// the library to the exported PDF. Tapping the highlighted spot or "Next" does
// the same thing. It starts by itself on a first install and from the menu.
// The web app's twin is web/src/ui/tour.ts: keep the steps the same.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/core/config.dart';
import '../../domain/core/model.dart';
import '../../routing/routes.dart';
import '../core/app_providers.dart';
import '../core/app_sheets.dart';
import '../core/theme.dart';
import '../core/zm_widgets.dart';
import '../fold/widgets/fold_tutorial_screen.dart' show TutorialHost;
import 'end_card.dart';

enum TourScreen { home, softPreview, newZine, editor, preview, export }

class TourStep {
  const TourStep(
    this.screen,
    this.target,
    this.title,
    this.text, {
    this.page = 1,
    this.cardTop = false,
  });
  final TourScreen screen;

  /// Id of the [TourTarget] to spotlight.
  final String target;
  final String title;
  final String text;

  /// Editor page the step is about.
  final int page;

  /// Keep the card at the top (the spotlight is big).
  final bool cardTop;
}

const tourSteps = [
  TourStep(
    TourScreen.home,
    'library',
    'Your library',
    'Every zine you make lives here. Here are two samples. Tap the one in front to open it.',
  ),
  TourStep(
    TourScreen.softPreview,
    'book',
    'Flip through it',
    'This is a flip-through preview of Soft Geometry. Use both arrows or swipe to turn pages, then Next.',
    cardTop: true,
  ),
  TourStep(
    TourScreen.home,
    'new',
    'Start a zine',
    'Tap New. We’ll make a third one together.',
  ),
  TourStep(
    TourScreen.newZine,
    'format',
    'Format and paper',
    'A mini-zine is one sheet, 8 pages and one cut. The form is filled in for you.',
  ),
  TourStep(
    TourScreen.newZine,
    'create',
    'Create it',
    'Tap Create. It opens Field Notes, already filled in.',
  ),
  TourStep(
    TourScreen.editor,
    'photo',
    'The cover photo',
    'Replace the photo here. This is optional.',
  ),
  TourStep(
    TourScreen.editor,
    'cover-title',
    'The cover title',
    'Type here to change the words on the cover.',
  ),
  TourStep(
    TourScreen.editor,
    'spread',
    'Tap to edit',
    'Tap the photo, the title or a box on the page and its tools show up in the settings.',
  ),
  TourStep(
    TourScreen.editor,
    'strip',
    'Other pages',
    'Pick a page in this strip to add photos and words to it.',
    page: 5,
  ),
  TourStep(
    TourScreen.editor,
    'page-kind',
    'Photo or text',
    'Any inside page can hold a photo or words. The back cover can take a photo too.',
    page: 5,
  ),
  TourStep(
    TourScreen.editor,
    'full-bleed',
    'Margins or full page',
    'Choose for each page, or use one choice on every page.',
    page: 4,
  ),
  TourStep(
    TourScreen.editor,
    'add-box',
    'Add your own boxes',
    'Put extra text or photo boxes on any page, and give text its own font and colour. While you drag a box, guide lines show the page centre.',
    page: 4,
  ),
  TourStep(
    TourScreen.editor,
    'editor-preview',
    'Preview it',
    'Tap the book to flip through your zine.',
    page: 4,
  ),
  TourStep(
    TourScreen.preview,
    'fold',
    'How to fold',
    'Tap How to fold to watch it. Close it to come back to the tour.',
  ),
  TourStep(
    TourScreen.preview,
    'to-export',
    'Export',
    'Happy with it? Tap Export PDF.',
  ),
  TourStep(
    TourScreen.export,
    'file-type',
    'Pick a file type',
    'PDF is best for printing. JPEG or PNG saves the same printable sheet as a picture.',
  ),
  TourStep(
    TourScreen.export,
    'export-pdf',
    'Save it',
    'Tap Export to save it. The tour’s export doesn’t use a free one. Next finishes without one.',
  ),
];

int _stepOf(String target) => tourSteps.indexWhere((s) => s.target == target);
final _createStep = _stepOf('create'), _foldStep = _stepOf('fold');

/// The tour's state. One per app; the screens report to it through
/// [observer] and a few direct calls.
class Tour extends ChangeNotifier {
  Tour._();
  static final instance = Tour._();

  final navigator = GlobalKey<NavigatorState>();
  late final NavigatorObserver observer = _TourObserver(this);

  int? step;
  String? _softId;

  /// Field Notes: what Create opens during the tour.
  String? fieldId;

  /// Set by the open editor so the tour can show a given page.
  void Function(int page)? editorPage;

  TourScreen _screen = TourScreen.home;
  int _popups = 0;
  bool _moving = false;
  bool _inFold = false;
  bool _starting = false;
  final _targets = <_TourTargetState>{};

  bool get active => step != null;
  bool get onExportStep => step == tourSteps.length - 1;
  bool get covered => _popups > 0 || _inFold;

  /// Field Notes stays out of the library until the tour "creates" it.
  String? get hiddenId => active && step! <= _createStep ? fieldId : null;
  String? get focusId => active && step! <= 2 ? _softId : null;

  ProviderContainer? get _container {
    final c = navigator.currentContext;
    return c == null ? null : ProviderScope.containerOf(c, listen: false);
  }

  /// First install: start once, unless it was already seen.
  void autoStart() {
    if (active || _starting) return;
    _starting = true;
    Future(() async {
      final repo = _container?.read(appServicesProvider).repo;
      if (repo != null && await repo.getMeta('tourSeen') != true) await start();
      _starting = false;
    });
  }

  Future<void> start() async {
    final container = _container;
    if (container == null) return;
    final library = container.read(libraryProvider.notifier);
    await library.addSamples(); // only what is missing
    await container.read(appServicesProvider).repo.setMeta('tourSeen', true);
    final zines = container.read(libraryProvider).requireValue.zines;
    Zine? named(String name) =>
        zines.where((z) => z.sample == true && z.name == name).firstOrNull;
    final soft = named('Soft Geometry') ?? zines.firstOrNull;
    final field = named('Field Notes') ?? zines.lastOrNull;
    if (soft == null || field == null) return;
    _softId = soft.id;
    fieldId = field.id;
    _moving = true;
    navigator.currentState?.popUntil((r) => r.isFirst);
    _moving = false;
    _screen = TourScreen.home;
    _popups = 0;
    _inFold = false;
    step = 0;
    notifyListeners();
  }

  void next() {
    final i = step;
    if (i == null) return;
    if (i == _foldStep) return _showFold();
    if (i == tourSteps.length - 1) return finish();
    goTo(i + 1);
  }

  void back() {
    final i = step;
    if (i != null && i > 0) goTo(i - 1);
  }

  /// Moves to step [i], opening whichever screen it happens on.
  void goTo(int i) {
    final nav = navigator.currentState;
    if (nav == null || !active) return;
    final to = tourSteps[i];
    step = i;
    FocusManager.instance.primaryFocus?.unfocus();
    if (to.screen != _screen) {
      _moving = true;
      nav.popUntil((r) => r.isFirst);
      final context = nav.context;
      switch (to.screen) {
        case TourScreen.home:
          break;
        case TourScreen.softPreview:
          openPreview(context, _softId!);
        case TourScreen.newZine:
          openNew(context);
        case TourScreen.editor:
          openEditor(context, fieldId!, page: to.page);
        case TourScreen.preview:
          openPreview(context, fieldId!);
        case TourScreen.export:
          openExport(context, fieldId!);
      }
      _screen = to.screen;
      _moving = false;
    }
    _showPage();
    notifyListeners();
  }

  void _showPage() {
    final i = step;
    if (i == null || tourSteps[i].screen != TourScreen.editor) return;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => editorPage?.call(tourSteps[i].page),
    );
  }

  void _showFold() {
    final nav = navigator.currentState;
    final zine = _container?.read(libraryProvider).value?.byId(fieldId ?? '');
    if (nav == null || zine == null) return goTo(_foldStep + 1);
    if (TutorialHost.available) {
      openFoldHelp(nav.context, zine);
    } else {
      openFoldSteps(nav.context, mini: zine.format == ZineFormat.mini);
    }
  }

  /// Whether the tour's export may skip the monthly allowance (once ever).
  Future<bool> takeFreeExport() async =>
      await _container
          ?.read(appServicesProvider)
          .repo
          .getMeta('tourExportUsed') !=
      true;

  Future<void> exported() async {
    await _container
        ?.read(appServicesProvider)
        .repo
        .setMeta('tourExportUsed', true);
    finish();
  }

  void skip() => _end();

  void finish() {
    _end();
    final context = navigator.currentContext;
    if (context != null) showTourEndCard(context);
  }

  void _end() {
    if (!active) return;
    step = null;
    _inFold = false;
    _moving = true;
    navigator.currentState?.popUntil((r) => r.isFirst);
    _moving = false;
    _screen = TourScreen.home;
    notifyListeners();
  }

  /// A test starts each app from nothing.
  @visibleForTesting
  void reset() {
    step = null;
    editorPage = null;
    _screen = TourScreen.home;
    _popups = 0;
    _moving = _inFold = _starting = false;
  }

  // ---- what the person does on the real screens ----

  void _pushed(Route<dynamic> route) {
    if (route is PopupRoute) {
      _popups++;
      return _later(notifyListeners);
    }
    final i = step;
    if (i == null || _moving) return;
    final name = route.settings.name;
    if (i == _foldStep && name == '/fold') {
      _inFold = true;
      return _later(notifyListeners);
    }
    // The steps whose highlighted button opens the next screen.
    final expected = name ==
        switch (tourSteps[i].target) {
          'library' || 'editor-preview' => '/preview',
          'new' => '/new',
          'create' => '/editor',
          'to-export' => '/export',
          _ => '',
        };
    if (expected) {
      step = i + 1;
      _screen = tourSteps[i + 1].screen;
      _later(notifyListeners);
    } else if (name != null) {
      // Wandered off: come back to the step's screen.
      _screen = TourScreen.home;
      if (tourSteps[i].screen == TourScreen.home) {
        _later(() => navigator.currentState?.popUntil((r) => r.isFirst));
      } else {
        _later(() => goTo(i));
      }
    }
  }

  void _popped(Route<dynamic> route) {
    if (route is PopupRoute) {
      _popups = math.max(0, _popups - 1);
      // The picture steps shown for "How to fold" were closed.
      if (_popups == 0 && step == _foldStep && !_moving) {
        return _later(() => goTo(_foldStep + 1));
      }
      return _later(notifyListeners);
    }
    final i = step;
    if (i == null || _moving || route.settings.name == null) return;
    if (_inFold && route.settings.name == '/fold') {
      _inFold = false;
      // A failed 3D view opens the picture steps next; wait for those.
      return _later(() {
        if (_popups == 0) goTo(_foldStep + 1);
      });
    }
    // The system back button: one step back.
    _screen = TourScreen.home;
    _later(() => goTo(math.max(0, i - 1)));
  }

  void _later(void Function() f) {
    WidgetsBinding.instance.addPostFrameCallback((_) => f());
    WidgetsBinding.instance.scheduleFrame();
  }
}

class _TourObserver extends NavigatorObserver {
  _TourObserver(this.tour);
  final Tour tour;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      tour._pushed(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (newRoute != null) tour._pushed(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      tour._popped(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) tour._popped(route);
  }
}

/// Marks a widget the tour can spotlight.
class TourTarget extends StatefulWidget {
  const TourTarget({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<TourTarget> createState() => _TourTargetState();
}

class _TourTargetState extends State<TourTarget> {
  ModalRoute<dynamic>? route;

  @override
  void initState() {
    super.initState();
    Tour.instance._targets.add(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    Tour.instance._targets.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Draws the spotlight and the step card above every screen.
class TourOverlay extends StatefulWidget {
  const TourOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay>
    with SingleTickerProviderStateMixin {
  final _tour = Tour.instance;
  late final Ticker _ticker;
  Rect? _hole;
  bool _inArea = false;
  Rect? _ring; // the target itself, when it is inside a scrolling area
  int? _shownStep;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => _measure());
    _tour.addListener(_changed);
  }

  @override
  void dispose() {
    _tour.removeListener(_changed);
    _ticker.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (_tour.active && !_ticker.isActive) _ticker.start();
    if (!_tour.active && _ticker.isActive) _ticker.stop();
    setState(() {
      if (_shownStep != _tour.step) _hole = _ring = null;
    });
  }

  /// Follows the target as it scrolls and animates.
  void _measure() {
    final i = _tour.step;
    final mine = context.findRenderObject();
    if (i == null || mine is! RenderBox || !mine.hasSize) return;
    Rect? found;
    Rect? ring;
    var inArea = false;
    for (final t in _tour._targets) {
      if (t.widget.id != tourSteps[i].target ||
          !t.mounted ||
          !(t.route?.isCurrent ?? false)) {
        continue;
      }
      final box = t.context.findRenderObject();
      if (box is! RenderBox || !box.hasSize || !box.attached) continue;
      if (_shownStep != i) {
        _shownStep = i;
        Scrollable.ensureVisible(t.context, alignment: 0.5);
        return;
      }
      final screen = Offset.zero & mine.size;
      found = (box.localToGlobal(Offset.zero, ancestor: mine) & box.size)
          .inflate(6)
          .intersect(screen);
      // Inside a scrolling area (the editor's settings): the whole area stays
      // reachable so it can be scrolled, and the ring only shows the part of
      // the target that is in view.
      final area = Scrollable.maybeOf(t.context)?.context.findRenderObject();
      if (area is RenderBox && area.hasSize) {
        final view =
            (area.localToGlobal(Offset.zero, ancestor: mine) & area.size)
                .intersect(screen);
        final seen = found.intersect(view);
        ring = seen.width > 8 && seen.height > 8 ? seen : null;
        found = view;
        inArea = true;
      }
      break;
    }
    if (found != _hole || ring != _ring || inArea != _inArea) {
      setState(() {
        _inArea = inArea;
        _hole = found;
        _ring = ring;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (_tour.active && !_tour.covered)
        Positioned.fill(child: _layer(context, _tour.step!)),
    ],
  );

  Widget _layer(BuildContext context, int i) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final media = MediaQuery.of(context);
      final hole = _hole;
      Widget block(Rect r) => Positioned.fromRect(
        rect: r,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          onPanUpdate: (_) {},
        ),
      );
      // The card keeps to the half of the screen the spotlight isn't in.
      final atTop =
          tourSteps[i].cardTop ||
          (hole != null &&
              hole.center.dy > (size.height - media.viewInsets.bottom) / 2);
      return Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(painter: _Spot(hole, _ring, _inArea)),
            ),
          ),
          if (hole == null)
            block(Offset.zero & size)
          else ...[
            block(Rect.fromLTRB(0, 0, size.width, hole.top)),
            block(Rect.fromLTRB(0, hole.bottom, size.width, size.height)),
            block(Rect.fromLTRB(0, hole.top, hole.left, hole.bottom)),
            block(Rect.fromLTRB(hole.right, hole.top, size.width, hole.bottom)),
          ],
          Positioned(
            left: 12,
            right: 12,
            top: atTop ? media.padding.top + 12 : null,
            bottom: atTop
                ? null
                : math.max(media.padding.bottom, media.viewInsets.bottom) + 12,
            child: Align(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: _card(i),
              ),
            ),
          ),
        ],
      );
    },
  );

  Widget _card(int i) {
    final s = tourSteps[i];
    return Material(
      key: const Key('tour-card'),
      color: Zm.surface,
      elevation: 8,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.title, style: zmItemTitle),
                  const SizedBox(height: 4),
                  Text(s.text, style: zmItemSub),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  key: const Key('tour-skip'),
                  onPressed: _tour.skip,
                  child: Text('Skip', style: zmNoteInk),
                ),
                const Spacer(),
                Text('${i + 1}/${tourSteps.length}', style: zmNoteInk),
                const SizedBox(width: 4),
                Semantics(
                  button: true,
                  label: 'Previous step',
                  child: IconButton(
                    key: const Key('tour-back'),
                    visualDensity: VisualDensity.compact,
                    onPressed: i == 0 ? null : _tour.back,
                    icon: const Icon(Icons.arrow_back, size: 18),
                  ),
                ),
                const SizedBox(width: 4),
                ZmButton(
                  key: const Key('tour-next'),
                  label: i == tourSteps.length - 1 ? 'Finish' : 'Next',
                  small: true,
                  onPressed: _tour.next,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Spot extends CustomPainter {
  const _Spot(this.hole, this.ring, this.inArea);
  final Rect? hole;

  /// Lit and outlined instead of the hole when the hole is a scrolling area.
  final Rect? ring;
  final bool inArea;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Path()..addRect(Offset.zero & size);
    final h = hole;
    if (h == null) {
      canvas.drawPath(dim, Paint()..color = ZmFixed.printInk.withAlpha(0x8C));
      return;
    }
    // Inside a scrolling area only the target is lit; the area itself stays reachable to scroll (#103).
    final lit = inArea ? ring : h;
    if (lit == null) {
      canvas.drawPath(dim, Paint()..color = ZmFixed.printInk.withAlpha(0x8C));
      return;
    }
    final spot = RRect.fromRectAndRadius(lit, const Radius.circular(14));
    canvas.drawPath(
      Path.combine(PathOperation.difference, dim, Path()..addRRect(spot)),
      Paint()..color = ZmFixed.printInk.withAlpha(0x8C),
    );
    // Dark ring with a white halo, so it shows on the white panel and on the dimmed page (#83).
    final ringRect = RRect.fromRectAndRadius(lit, const Radius.circular(14));
    for (final (width, color) in [(7.0, Colors.white), (3.0, Zm.action2)]) {
      canvas.drawRRect(
        ringRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_Spot old) =>
      old.hole != hole || old.ring != ring || old.inArea != inArea;
}
