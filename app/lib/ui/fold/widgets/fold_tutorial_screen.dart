// "How to fold a mini-zine" in 3D: the tutorial bundle in a WebView (D4c).
// The app renders the 8 pages with its own renderer and sends them in; the
// bundle reports ready/step/close and asks for the picture steps when it
// can't run (no WebGL). Interface: docs/fold-tutorial-bundle.md.

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/jpeg/jpeg_encoder.dart';
import '../../../platform/render/render.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';

/// The bundle's last step (web/src/tutorial), counted from 0.
const _lastStep = 6;

const tutorialAsset = 'assets/tutorial/index.html';

/// Start message for the bundle: page size and the 8 pages as JPEG data URLs
/// (much faster to encode than PNG), with the user's content and with big
/// page numbers. Pages render in parallel.
Future<Map<String, Object?>> tutorialStartMessage(
  Zine zine,
  PreviewCache previews,
  JpegEncoder encoder, {
  double widthPx = 420,
}) async {
  await previews.load(pictureKeysOf(zine));
  Future<String> render(int p, {required bool test}) async {
    final r = await renderPageToImage(zine, p, widthPx, target: RenderTarget.print, getImage: previews.peek, test: test);
    final rgba = await r.image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final w = r.image.width, h = r.image.height;
    r.image.dispose();
    final jpeg = await encoder.encode(rgba!.buffer.asUint8List(), w, h, quality: 90);
    return 'data:image/jpeg;base64,${base64Encode(jpeg.bytes)}';
  }

  final size = zinePageSize(zine);
  final pages = await Future.wait([
    for (final test in [false, true])
      for (var p = 1; p <= 8; p++) render(p, test: test),
  ]);
  return {
    'pageWidthMm': size.widthMm,
    'pageHeightMm': size.heightMm,
    'filledPages': filledPageCount(zine),
    'pages': {'yours': pages.sublist(0, 8), 'numbers': pages.sublist(8)},
  };
}

/// One WebView with the tutorial page, loaded ahead of time (after the
/// library opens) and reused, so opening the tutorial skips the WebView's
/// start-up and the page load. Each visit calls start() again, which
/// rebuilds the 3D view in the same page.
class TutorialHost {
  TutorialHost._();
  static final instance = TutorialHost._();

  WebViewController? _web;
  Completer<bool> _loaded = Completer<bool>();
  void Function(Map<String, dynamic> msg)? listener;

  WebViewController get controller {
    warmUp();
    return _web!;
  }

  /// True once the page has loaded, false if it failed.
  Future<bool> get loaded => _loaded.future;

  /// False in host tests, where no WebView exists.
  static bool get available => WebViewPlatform.instance != null;

  void warmUp() {
    if (_web != null || !available) return;
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Zm.mat)
      ..addJavaScriptChannel('ZmTutorial', onMessageReceived: (m) {
        try {
          listener?.call((jsonDecode(m.message) as Map).cast<String, dynamic>());
        } catch (_) {}
      })
      ..setNavigationDelegate(NavigationDelegate(
        // Stay inside the bundle: no links out.
        onNavigationRequest: (r) => r.url.startsWith('file:') || r.url.startsWith('about:')
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        onPageFinished: (_) {
          if (!_loaded.isCompleted) _loaded.complete(true);
        },
        onWebResourceError: (e) {
          if ((e.isForMainFrame ?? true) && !_loaded.isCompleted) _loaded.complete(false);
        },
      ))
      ..loadFlutterAsset(tutorialAsset);
  }

  /// After a failed load, the next visit tries again from scratch.
  void reset() {
    _web = null;
    _loaded = Completer<bool>();
  }
}

class FoldTutorialScreen extends ConsumerStatefulWidget {
  const FoldTutorialScreen({super.key, required this.zineId});

  /// Message types the bundle sent, in order; integration tests read it.
  @visibleForTesting
  static final messages = ValueNotifier<List<String>>(const []);

  final String zineId;

  @override
  ConsumerState<FoldTutorialScreen> createState() => _FoldTutorialScreenState();
}

class _FoldTutorialScreenState extends ConsumerState<FoldTutorialScreen> {
  final _host = TutorialHost.instance;
  bool _left = false;
  Timer? _closing;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _host.listener = _onMessage;
    _start();
  }

  void _onMessage(Map<String, dynamic> msg) {
    FoldTutorialScreen.messages.value = [...FoldTutorialScreen.messages.value, '${msg['type']}'];
    switch (msg['type']) {
      case 'close':
        // The bundle closes its sheet before asking for pictures or a
        // fallback, so wait a moment for either before leaving.
        _closing ??= Timer(const Duration(milliseconds: 250), _leave);
      case 'pictures':
        _closing?.cancel();
        _leave(pictures: true);
      case 'fallback':
        _closing?.cancel();
        _fallback(msg['reason'] as String?);
      case 'step':
        if (((msg['index'] as num?) ?? 0) >= _lastStep) _finished = true;
      default:
        break; // 'ready': nothing to do in the app
    }
  }

  /// Renders the pages while the page loads (or is already loaded), then
  /// starts the tutorial.
  Future<void> _start() async {
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return _leave();
    final services = ref.read(appServicesProvider);
    final web = _host.controller;
    final (msg, ok) = await (tutorialStartMessage(zine, services.previews, services.encoder), _host.loaded).wait;
    if (!mounted || _left) return;
    if (!ok) {
      _host.reset();
      return _fallback('The 3D view couldn’t load here.');
    }
    // The same look as the app; the bundle carries every mat's colours.
    final look = jsonEncode({'theme': Zm.palette.id, 'mode': Zm.night ? 'night' : 'day'});
    await web.setBackgroundColor(Zm.mat);
    await web.runJavaScript('Object.assign(document.documentElement.dataset, $look);');
    await web.runJavaScript('window.zmTutorial.start(${jsonEncode(msg)});');
  }

  void _fallback(String? reason) =>
      _leave(pictures: true, note: '${reason ?? 'This device can’t show 3D right now.'} Here are the steps as pictures.');

  /// The picture steps open over this screen, so whoever opened the guide
  /// hears about its end once.
  Future<void> _leave({bool pictures = false, String? note}) async {
    if (_left || !mounted) return;
    _left = true;
    final done = pictures ? await openFoldSteps(context, mini: true, note: note) : _finished;
    if (mounted) Navigator.of(context).pop(done);
  }

  @override
  void dispose() {
    _closing?.cancel();
    if (_host.listener == _onMessage) _host.listener = null;
    // Blank the reused page so the next visit never shows this zine first.
    _host.controller.runJavaScript("document.getElementById('tutorial')?.replaceChildren()").ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: zmBars(Zm.onMat),
        // The page draws the mat, its header and the paper with the folds; the
        // strips behind the system bars carry on in the same colours.
        child: Scaffold(
          backgroundColor: Zm.surface,
          body: ColoredBox(
            color: Zm.mat,
            child: SafeArea(
              bottom: false,
              child: Column(children: [
                Expanded(child: WebViewWidget(controller: _host.controller)),
                Container(height: MediaQuery.viewPaddingOf(context).bottom, color: Zm.surface),
              ]),
            ),
          ),
        ),
      );
}
