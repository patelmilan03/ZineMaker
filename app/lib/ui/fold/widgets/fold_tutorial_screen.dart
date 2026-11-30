// "How to fold a mini-zine" in 3D: the tutorial bundle in a WebView (D4c).
// The app renders the 8 pages with its own renderer and sends them in; the
// bundle reports ready/step/close and asks for the picture steps when it
// can't run (no WebGL). Interface: docs/fold-tutorial-bundle.md.

import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../domain/core/model.dart';
import '../../../platform/images/preview_cache.dart';
import '../../../platform/render/render.dart';
import '../../core/app_providers.dart';
import '../../core/app_sheets.dart';
import '../../core/theme.dart';

const tutorialAsset = 'assets/tutorial/index.html';

/// Start message for the bundle: page size and the 8 pages as PNG data URLs,
/// with the user's content and with big page numbers.
Future<Map<String, Object?>> tutorialStartMessage(Zine zine, PreviewCache previews, {double widthPx = 420}) async {
  await previews.load(imageIdsOf(zine));
  Future<String> render(int p, {required bool test}) async {
    final r = await renderPageToImage(zine, p, widthPx, target: RenderTarget.print, getImage: previews.peek, test: test);
    final png = await r.image.toByteData(format: ui.ImageByteFormat.png);
    r.image.dispose();
    return 'data:image/png;base64,${base64Encode(png!.buffer.asUint8List())}';
  }

  final size = zinePageSize(zine);
  return {
    'pageWidthMm': size.widthMm,
    'pageHeightMm': size.heightMm,
    'filledPages': filledPageCount(zine),
    'pages': {
      'yours': [for (var p = 1; p <= 8; p++) await render(p, test: false)],
      'numbers': [for (var p = 1; p <= 8; p++) await render(p, test: true)],
    },
  };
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
  late final WebViewController _web;
  bool _started = false;
  bool _left = false;
  Timer? _closing;

  @override
  void initState() {
    super.initState();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Zm.bgB)
      ..addJavaScriptChannel('ZmTutorial', onMessageReceived: (m) => _onMessage(m.message))
      ..setNavigationDelegate(NavigationDelegate(
        // Stay inside the bundle: no links out.
        onNavigationRequest: (r) => r.url.startsWith('file:') || r.url.startsWith('about:')
            ? NavigationDecision.navigate
            : NavigationDecision.prevent,
        // Start once the page has loaded (the web bundle sends 'ready' only
        // after start, once the 3D view is up).
        onPageFinished: (_) => _start(),
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) _fallback('The 3D view couldn’t load here.');
        },
      ))
      ..loadFlutterAsset(tutorialAsset);
  }

  Future<void> _onMessage(String raw) async {
    final Map<String, dynamic> msg;
    try {
      msg = (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      return;
    }
    FoldTutorialScreen.messages.value = [...FoldTutorialScreen.messages.value, '${msg['type']}'];
    switch (msg['type']) {
      case 'ready':
        await _start(); // no-op once started; older bundles send it on load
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
      default:
        break; // 'step': nothing to do in the app yet
    }
  }

  Future<void> _start() async {
    if (_started) return;
    _started = true;
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) return _leave();
    final msg = await tutorialStartMessage(zine, ref.read(appServicesProvider).previews);
    if (!mounted) return;
    await _web.runJavaScript('window.zmTutorial.start(${jsonEncode(msg)});');
  }

  void _fallback(String? reason) =>
      _leave(pictures: true, note: '${reason ?? 'This device can’t show 3D right now.'} Here are the steps as pictures.');

  void _leave({bool pictures = false, String? note}) {
    if (_left || !mounted) return;
    _left = true;
    final nav = Navigator.of(context);
    final ctx = nav.context;
    nav.pop();
    if (pictures) openFoldSteps(ctx, mini: true, note: note);
  }

  @override
  void dispose() {
    _closing?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Zm.surface,
        body: SafeArea(child: WebViewWidget(controller: _web)),
      );
}
