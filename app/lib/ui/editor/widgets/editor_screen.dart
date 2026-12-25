// Editor: an open book on its own mat, with a drawer of tools below it
// (Penpot page 16). State lives in EditorController; the book is in
// stage.dart and the drawer in dock.dart.

import 'dart:async';

import 'package:flutter/material.dart' hide TextField;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/model.dart';
import '../../../platform/images/photo_import.dart';
import '../../../platform/render/render.dart' show photoUnderTitle;
import '../../../routing/routes.dart';
import '../../core/app_providers.dart';
import '../../core/theme.dart';
import '../../core/tips.dart';
import '../../core/zm_widgets.dart';
import '../view_models/editor_controller.dart';
import 'dock.dart';
import 'photo_picker.dart';
import 'stage.dart';

class EditorScreen extends ConsumerStatefulWidget {
  const EditorScreen({super.key, required this.zineId, this.initialPage = 1, this.initialTab});

  final String zineId;
  final int initialPage;
  final EditorTab? initialTab;

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> with WidgetsBindingObserver {
  EditorController? _c;
  int? _busyPage;
  bool _zoom = false;
  bool _drawing = false, _zoomBefore = false;
  // Keeps the drawer (and the focused text field in it) alive when the layout
  // changes around it as the keyboard opens; without it the field was rebuilt,
  // lost focus and the keyboard closed again (#63).
  final _dockKey = GlobalKey(debugLabel: 'editor-dock');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final services = ref.read(appServicesProvider);
    final zine = ref.read(libraryProvider).value?.byId(widget.zineId);
    if (zine == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => Navigator.of(context).maybePop());
      return;
    }
    _c = EditorController(
      zine: zine,
      repo: services.repo,
      imageSize: services.previews.sizeOf,
      pixelsUnderTitle: (z) async {
        await services.previews.load([z.pages.first.photo?.pictureKey]);
        return photoUnderTitle(z, services.previews.peek);
      },
      initialPage: widget.initialPage,
      initialTab: widget.initialTab,
      memory: services.editMemory,
      onSaved: (z) => ref.read(libraryProvider.notifier).replaced(z),
    );
    services.previews.load(pictureKeysOf(zine));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) _c?.flush();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final c = _c;
    // Save; undo waits in memory for the next visit.
    if (c != null) unawaited(c.close().whenComplete(c.dispose));
    super.dispose();
  }

  /// Other screens read the saved zine, so save before opening one.
  Future<void> _open(Future<void> Function(BuildContext context, EditorController c) go) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await _c!.flush();
    if (mounted) await go(context, _c!);
  }

  void _back() {
    if (_c!.closeOne()) return;
    setState(() => _zoom = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return const Scaffold(body: ZmBackground(editor: true, child: SizedBox.expand()));
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => PopScope(
        canPop: c.tray == null && c.item == null && c.sticker == null && !_zoom,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          body: ZmBackground(
            editor: true,
            child: TipHost(
              tip: Tip.editor,
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.keyZ, control: true): c.undo,
                  const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): c.redo,
                  const SingleActivator(LogicalKeyboardKey.keyY, control: true): c.redo,
                },
                child: Column(children: [
                  ColoredBox(color: Zm.edDeep, child: SafeArea(bottom: false, child: _header(c))),
                  Expanded(child: LayoutBuilder(builder: (context, box) => _body(c, box))),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(EditorController c, BoxConstraints box) {
    // One page fills the screen while drawing on it.
    if (_drawing != (c.tray == Tray.draw)) {
      _drawing = !_drawing;
      if (_drawing) _zoomBefore = _zoom;
      _zoom = _drawing || _zoomBefore;
    }
    // The Scaffold strips the keyboard inset from its body's MediaQuery, so
    // read it from above the Scaffold.
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    // Beside each other on tablets and on a phone held sideways.
    final wide = box.maxWidth >= 560 && box.maxWidth > box.maxHeight;
    final stage = EditorStage(
      controller: c,
      busyPage: _busyPage,
      onPick: _pick,
      pager: !typing && (c.tray == null || c.tray == Tray.draw || wide),
      zoom: _zoom,
      onZoom: () => setState(() => _zoom = !_zoom),
    );
    final dock = KeyedSubtree(
      key: _dockKey,
      child: EditorDock(controller: c, typing: typing, side: wide, onPick: _pick, open: _open),
    );
    if (wide) {
      final width = (box.maxWidth * 0.42).clamp(300.0, 420.0);
      return Row(children: [
        if (!typing) Expanded(child: stage),
        SizedBox(width: typing ? box.maxWidth : width, child: dock),
      ]);
    }
    return Column(children: [
      Expanded(child: stage),
      // The page stays in view while typing (#74).
      ConstrainedBox(constraints: BoxConstraints(maxHeight: box.maxHeight * (typing ? 0.62 : 0.56)), child: dock),
    ]);
  }

  Widget _header(EditorController c) {
    final status = switch (c.status) {
      SaveStatus.saving => 'Saving',
      SaveStatus.error => 'Not saved',
      SaveStatus.saved => 'Saved',
    };
    return IconTheme(
      data: IconThemeData(color: Zm.onEd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(children: [
          ZmIconButton(icon: 'back', label: 'Back', color: Zm.onEd, onPressed: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Semantics(
              button: true,
              label: 'Rename ${c.zine.name}. $status',
              onTap: () => _rename(c),
              excludeSemantics: true,
              child: InkWell(
                onTap: () => _rename(c),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(c.zine.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: zmTitle.copyWith(fontSize: 18, color: Zm.onEd)),
                    Text(status, maxLines: 1, style: zmSub.copyWith(fontSize: 14, color: Zm.edPale)),
                  ]),
                ),
              ),
            ),
          ),
          ZmIconButton(key: const Key('undo'), icon: 'undo', label: 'Undo', size: 44, color: Zm.onEd, onPressed: c.canUndo ? c.undo : null),
          ZmIconButton(key: const Key('redo'), icon: 'redo', label: 'Redo', size: 44, color: Zm.onEd, onPressed: c.canRedo ? c.redo : null),
          ZmIconButton(
            icon: 'book',
            label: 'Preview',
            size: 44,
            color: Zm.onEd,
            onPressed: () => _open((context, c) => openPreview(context, c.zine.id, from: From.editor, page: c.selected)),
          ),
          ZmIconButton(
            icon: 'share',
            label: 'Print or share',
            color: Zm.onEd,
            onPressed: () => _open((context, c) => openPrintCheck(context, c.zine.id)),
          ),
        ]),
      ),
    );
  }

  Future<void> _rename(EditorController c) async {
    final v = await promptDialog(context,
        title: 'Rename zine', label: 'Name', value: c.zine.name, maxLength: textLimits.name, confirmLabel: 'Rename');
    if (v != null) c.rename(v);
  }

  /// Picks a photo for the page, or for the added box [itemId].
  Future<void> _pick(int page, [String? itemId]) async {
    final c = _c!;
    final services = ref.read(appServicesProvider);
    final bytes = await pickPhotoBytes();
    if (bytes == null || !mounted) return;
    setState(() => _busyPage = page);
    try {
      final rec = await services.importer.importBytes(bytes, c.zine.id);
      await services.images.putImage(rec);
      await services.previews.load([rec.id]);
      itemId == null ? c.setPhoto(page, rec.id) : c.setItemPhoto(page, itemId, rec.id);
    } on PhotoImportError catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (e) {
      debugPrint('[editor] photo: $e');
      if (mounted) toast(context, 'Couldn’t add that photo.', error: true);
    } finally {
      if (mounted) setState(() => _busyPage = null);
    }
  }
}
