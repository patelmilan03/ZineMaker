// The editor's drawer: four tabs (Photo, Text, Page, Zine) of tool tiles. A
// tool with settings opens a tray in place of the tiles.

import 'dart:async';

import 'package:flutter/material.dart' hide TextField;
import 'package:flutter/material.dart' as m show TextField;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/core/config.dart';
import '../../../domain/core/decor.dart';
import '../../../domain/core/items.dart';
import '../../../domain/core/layout.dart';
import '../../../domain/core/looks.dart';
import '../../../domain/core/model.dart';
import '../../../domain/core/rich_text.dart' show MarkFlag;
import '../../../platform/render/render.dart' show hexColor, pageTextLayout;
import '../../../routing/routes.dart';
import '../../core/app_sheets.dart';
import '../../core/background_widgets.dart';
import '../../core/page_grid.dart' show pageName;
import '../../core/theme.dart';
import '../../core/zm_icons.dart';
import '../../core/zm_widgets.dart';
import '../../new_zine/widgets/details_screen.dart' show paperOptions, sizeNote;
import '../view_models/editor_controller.dart';
import 'look_picker.dart';
import 'sticker_picker.dart';

typedef PickPhoto = Future<void> Function(int page, [String? itemId]);

/// Saves the zine, then opens another screen.
typedef OpenScreen = Future<void> Function(Future<void> Function(BuildContext context, EditorController c) go);

const _wordsName = {
  TextField.title: 'Cover title',
  TextField.caption: 'Caption',
  TextField.body: 'Page text',
  TextField.backText: 'Back cover line',
};

/// A message just above the drawer.
void _sayAbove(BuildContext context, String message, {String? action, VoidCallback? onAction}) {
  final drawer = context is StatefulElement && context.state is _EditorDockState
      ? context.state as _EditorDockState
      : context.findAncestorStateOfType<_EditorDockState>()!;
  final beside = drawer.widget.side;
  toast(context, message, action: action, onAction: onAction, above: beside ? 12 : (drawer.context.size?.height ?? 80) + 10);
}

class EditorDock extends ConsumerStatefulWidget {
  const EditorDock({super.key, required this.controller, required this.typing, required this.side, required this.onPick, required this.open});

  final EditorController controller;

  /// The keyboard is up: only the text field and its buttons stay (#74).
  final bool typing;

  /// Beside the book instead of below it.
  final bool side;
  final PickPhoto onPick;
  final OpenScreen open;

  @override
  ConsumerState<EditorDock> createState() => _EditorDockState();
}

class _EditorDockState extends ConsumerState<EditorDock> {
  bool _folded = false;

  EditorController get c => widget.controller;

  @override
  Widget build(BuildContext context) {
    final tray = c.tray;
    final bottom = widget.typing ? 0.0 : MediaQuery.paddingOf(context).bottom;
    final folded = _folded && tray == null && !widget.side;
    final content = tray == null
        ? _tiles()
        : _Tray(key: ValueKey('tray-${tray.name}-${c.selected}-${c.item?.id}'), controller: c, tray: tray);
    return Container(
      key: const Key('dock'),
      decoration: Zm.panelBox(raised: true),
      child: Column(mainAxisSize: widget.side ? MainAxisSize.max : MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (tray != null)
          _trayHead(tray)
        else ...[
          if (!widget.side)
            Semantics(
              button: true,
              label: folded ? 'Open the tools' : 'Fold the tools away',
              excludeSemantics: true,
              onTap: () => setState(() => _folded = !_folded),
              child: GestureDetector(
                key: const Key('dock-grip'),
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _folded = !_folded),
                onVerticalDragEnd: (d) => setState(() => _folded = d.velocity.pixelsPerSecond.dy > 0),
                child: SizedBox(height: 26, child: Center(child: Container(width: 40, height: 4, color: Zm.optionBorder))),
              ),
            ),
          _tabs(folded),
        ],
        if (!folded)
          Flexible(
            fit: widget.side ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              key: PageStorageKey('dock-${c.tab.name}-${tray?.name}'),
              padding: EdgeInsets.fromLTRB(14, tray == null ? 12 : 4, 14, 14 + bottom),
              child: content,
            ),
          )
        else
          SizedBox(height: bottom),
      ]),
    );
  }

  Widget _trayHead(Tray tray) {
    final title = switch (tray) {
      Tray.write => c.item != null ? 'Text box' : _wordsName[c.wordsField(c.selected)]!,
      _ => tray.label,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 8),
      child: Row(children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: zmH2))),
        ZmButton(
          key: const Key('tray-done'),
          label: tray == Tray.oneLook ? 'Cancel' : 'Done',
          kind: ZmButtonKind.secondary,
          small: true,
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            c.openTray(null);
          },
        ),
      ]),
    );
  }

  Widget _tabs(bool folded) => DecoratedBox(
        decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: Zm.subtle, width: Zm.borderWidth))),
        child: Row(children: [
          for (final t in EditorTab.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: t == c.tab,
                inMutuallyExclusiveGroup: true,
                child: Material(
                  color: t == c.tab && !folded ? Zm.solid : Colors.transparent,
                  child: InkWell(
                    key: Key('tab-${t.name}'),
                    onTap: () {
                      setState(() => _folded = false);
                      c.setTab(t);
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 50),
                      child: Center(
                        child: Text(t.label, style: zmLabel.copyWith(fontSize: 16, color: t == c.tab && !folded ? Zm.onSolid : Zm.text)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );

  // ---------------------------------------------------------------- tiles

  Widget _tiles() {
    final (tools, after) = c.sticker != null ? _stickerTools() : switch (c.tab) {
      EditorTab.photo => _photoTools(),
      EditorTab.text => _textTools(),
      EditorTab.page => _pageTools(),
      EditorTab.zine => _zineTools(),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (var i = 0; i < tools.length; i += 4)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var j = i; j < i + 4; j++) ...[
                if (j > i) const SizedBox(width: 8),
                Expanded(child: j < tools.length ? tools[j] : const SizedBox()),
              ],
            ]),
          ),
        ),
      ...after,
    ]);
  }

  ToolTile _tool(String id, String icon, String label, VoidCallback? onTap, {String? semantics}) =>
      ToolTile(key: Key('tool-$id'), icon: icon, label: label, semantics: semantics, onTap: onTap);

  ToolTile _opens(Tray tray, String icon, {String? label, bool on = true}) =>
      _tool(tray.name, icon, label ?? tray.label, on ? () => c.openTray(tray) : null);

  Widget _hint(String text) => Padding(padding: const EdgeInsets.only(top: 10), child: Text(text, style: zmNoteInk));

  /// Moving, copying and removing the selected box.
  List<Widget> _boxTools() => [
        _opens(Tray.place, 'place'),
        _tool('rotate', 'rotR', 'Rotate', () => c.updateItem((it) => it.copyWith(rotation: (it.rotation + 90) % 360))),
        _tool('copy', 'copy', 'Copy', c.copyItem),
        _tool('remove', 'trash', 'Remove', c.removeItem, semantics: 'Remove this box'),
      ];

  void _addBox(ItemKind kind) {
    final id = c.addItem(kind);
    kind == ItemKind.photo ? widget.onPick(c.selected, id) : c.openTray(Tray.write);
  }

  (List<Widget>, List<Widget>) _stickerTools() => (
        [
          _tool('copy', 'copy', 'Copy', c.copySticker),
          _tool('to-front', 'front', 'To front', c.stickerToFront),
          _opens(Tray.stickerColour, 'drop'),
          _opens(Tray.stickerTurn, 'turn', label: 'Turn'),
          _tool('remove', 'trash', 'Remove', c.removeSticker, semantics: 'Remove this sticker'),
        ],
        [
          _hint('Drag to move. Pinch to resize, twist to turn.'),
          const SizedBox(height: 10),
          ZmButton(key: const Key('sticker-done'), label: 'Done', kind: ZmButtonKind.secondary, wide: true, onPressed: () => c.selectSticker(c.selected, null)),
        ],
      );

  (List<Widget>, List<Widget>) _photoTools() {
    // One of the photos of the page's layout is edited like the page's photo.
    final placed = c.inLayout;
    final it = placed ? null : c.item;
    final has = c.photo != null;
    final own = placed || (it == null && c.photoCapable(c.selected));
    return (
      [
        _tool('add-photo', 'imagePlus', has ? 'Replace' : 'Add photo', () {
          it != null || own ? widget.onPick(c.selected, c.item?.id) : _addBox(ItemKind.photo);
        }),
        _opens(Tray.crop, 'crop', on: has),
        _opens(Tray.fit, 'edge', on: has),
        _opens(Tray.straighten, 'straighten', on: has),
        _opens(Tray.look, 'look', on: has),
        if (it != null)
          ..._boxTools()
        else ...[
          _tool('rotate', 'rotR', 'Rotate', has ? () => c.quarterTurn(1) : null),
          _tool('caption', 'caption', 'Caption', own ? _addCaption : null),
          _tool('remove', 'trash', 'Remove', has ? c.removePhoto : null, semantics: 'Remove the photo'),
        ],
      ],
      [
        if (it != null)
          _hint('Drag the box to move it, or its corner to resize it.')
        else if (!own)
          _hint('This page holds words. A photo goes on top in its own box.')
        else if (has)
          _hint(placed || c.photoMoves(c.selected) ? 'Drag the photo to move it in its frame. Pinch to zoom.' : 'Tap the photo to move it. Swipe to turn the page.'),
      ],
    );
  }

  /// A line of words over the bottom of the photo.
  void _addCaption() {
    c.addItem(ItemKind.text, at: (x: 0.08, y: 0.82, w: 0.84, h: 0.12));
    c.openTray(Tray.write);
  }

  (List<Widget>, List<Widget>) _textTools() {
    final it = c.item?.kind == ItemKind.text ? c.item : null;
    final field = c.wordsField(c.selected);
    final has = it != null || field != null;
    return (
      [
        _opens(Tray.font, 'font', on: has),
        _opens(Tray.size, 'size', on: it != null || field == TextField.body),
        _opens(Tray.align, 'align', on: has),
        if (it != null) ...[_opens(Tray.colour, 'drop'), ..._boxTools()],
        if (it == null && field == TextField.title) _opens(Tray.titleStyle, 'palette', on: c.zine.pageFullBleed(1)),
        if (it == null && c.role == PageRole.text) _opens(Tray.layout, 'text', label: 'Kind'),
      ],
      [
        const SizedBox(height: 10),
        ZmButton(
          key: const Key('write'),
          label: has ? 'Write' : 'Add text to this page',
          kind: ZmButtonKind.secondary,
          wide: true,
          onPressed: () => has ? c.openTray(Tray.write) : _addBox(ItemKind.text),
        ),
      ],
    );
  }

  (List<Widget>, List<Widget>) _pageTools() {
    final p = c.selected;
    final facing = p > 1 && p < c.zine.pageCount;
    final bleed = c.bleeds;
    return (
      [
        _opens(Tray.layout, 'layout'),
        _opens(Tray.background, 'grid', label: 'Background'),
        _tool(
          'margins',
          'edge',
          'Margins',
          c.canBleed
              ? () {
                  c.setPageBleed(!bleed);
                  _sayAbove(context, bleed ? 'White border added.' : 'The photo now fills the page.');
                }
              : null,
        ),
        _tool('swap', 'swap', 'Swap', facing ? () => c.swapLayout(spreadOnly: true) : null, semantics: 'Swap the two pages'),
        _opens(Tray.stickers, 'star'),
        _opens(Tray.draw, 'pen'),
        _tool('add-item-photo', 'imagePlus', 'Add photo', () => _addBox(ItemKind.photo), semantics: 'Add a photo box'),
        _tool('add-item-text', 'size', 'Add text', () => _addBox(ItemKind.text), semantics: 'Add a text box'),
      ],
      const [],
    );
  }

  (List<Widget>, List<Widget>) _zineTools() => (
        [
          _tool('format', 'format', 'Format', () async {
            final choice = await pickFormat(context, ref, c.zine);
            if (choice != null) c.changeFormat(choice.format, choice.pageCount);
          }),
          _tool('pages', 'pages', 'Pages', () => widget.open(openPages)),
          _opens(Tray.paper, 'paper'),
          _opens(Tray.background, 'grid', label: 'Background'),
          _opens(Tray.oneLook, 'look', label: 'One look', on: c.photoCount > 0),
          _tool('swap-all', 'swap', 'Swap sides', () {
            c.swapLayout();
            _sayAbove(context, 'Photo and word sides swapped on every spread.');
          }),
          _tool('preview', 'book', 'Preview', () => widget.open((context, c) => openPreview(context, c.zine.id, from: From.editor, page: c.selected))),
          _tool('print-check', 'check', 'Print check', () => widget.open((context, c) => openPrintCheck(context, c.zine.id))),
          _tool('how-to-fold', 'fold', 'Fold', () => widget.open((context, c) async => openFoldHelp(context, c.zine)), semantics: 'How to fold'),
        ],
        const [],
      );
}

// ---------------------------------------------------------------- trays

class _Tray extends ConsumerWidget {
  const _Tray({super.key, required this.controller, required this.tray});

  final EditorController controller;
  final Tray tray;

  static Widget _gap([double h = 14]) => SizedBox(height: h);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = controller;
    final it = c.item;
    final children = switch (tray) {
      Tray.crop => _crop(),
      Tray.straighten => [
          LabeledSlider(
            label: 'Angle',
            value: c.photo!.fine,
            min: photoLimits.fineRotateMin,
            max: photoLimits.fineRotateMax,
            step: 0.5,
            format: (x) => '${x > 0 ? '+' : ''}${x == x.roundToDouble() ? x.round() : x}°',
            onChanged: (x) => c.editPhoto((p) => p.copyWith(fine: x), live: true),
            onChangeEnd: (_) => c.endLive(),
          ),
        ],
      Tray.fit => _fit(context),
      Tray.look => _look(),
      Tray.oneLook => [_OneLook(controller: c)],
      Tray.stickers => [StickerPicker(onPick: c.addSticker)],
      Tray.stickerColour => [
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final color in stickerColors) _swatch(color, c.sticker!.color, (v) => c.updateSticker((s) => s.copyWith(color: v))),
          ]),
        ],
      Tray.stickerTurn => _stickerTurn(),
      Tray.draw => _draw(),
      Tray.write => [it != null ? _ItemText(key: ValueKey(it.id), controller: c) : _PageText(controller: c)],
      Tray.font => [_FontGrid(value: it?.font ?? c.page.textStyle?.font ?? defaultFont, onChanged: (f) => _refused(context, it == null ? c.setTextFont(f) : _set((i) => i.copyWith(font: f))))],
      Tray.size => [
          Segmented<TextSize>(
            label: 'Text size',
            options: const [SegOption(TextSize.small, 'Small'), SegOption(TextSize.medium, 'Medium'), SegOption(TextSize.large, 'Large')],
            value: it?.size ?? c.page.textSize,
            onChanged: (v) => it == null ? c.setTextSize(v) : _set((i) => i.copyWith(size: v)),
          ),
        ],
      Tray.align => [_align(context)],
      Tray.colour => [
          Wrap(spacing: 4, runSpacing: 4, children: [
            for (final color in ItemColor.values)
              _Swatch(
                key: Key('item-color-${color.name}'),
                hex: color.hex,
                label: color.label,
                selected: it!.color == color,
                onTap: () => _set((i) => i.copyWith(color: color)),
              ),
          ]),
        ],
      Tray.titleStyle => _titleStyle(),
      Tray.place => _place(it!),
      Tray.layout => _layout(),
      Tray.background => [_Background(controller: c)],
      Tray.paper => [
          Segmented<Paper>(label: 'Paper size', options: paperOptions, value: c.zine.paper, onChanged: c.setPaper),
          _gap(10),
          Text(sizeNote(c.zine.format, c.zine.pageCount, c.zine.paper), style: zmNoteInk),
        ],
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: children);
  }

  bool _set(PageItem Function(PageItem) f) {
    controller.updateItem(f);
    return true;
  }

  void _refused(BuildContext context, bool fits) {
    if (!fits) _sayAbove(context, 'The words would not fit on this page that way.');
  }

  static Widget _swatch(String hex, String? value, ValueChanged<String> onPick) =>
      _Swatch(key: Key('color-${hex.substring(1)}'), hex: hex, label: decorColorNames[hex]!, selected: hex == value, onTap: () => onPick(hex));

  List<Widget> _look() {
    final c = controller;
    final photo = c.photo!;
    return [
      LookPicker(imageId: photo.imageId, value: photo.look, onChanged: c.setLook),
      if (photo.look.look == PhotoLook.riso) ...[
        _gap(12),
        Text('Two inks', style: zmLabel),
        _gap(6),
        InkPicker(value: photo.look.inksOrDefault, onChanged: (i) => c.setLook(photo.look.withInks(i))),
      ],
      if (photo.look.look?.usesDots ?? false) ...[
        _gap(12),
        LabeledSlider(
          label: 'Dot size',
          value: photo.look.dotOrDefault,
          min: 0,
          max: 1,
          step: 0.05,
          format: (v) => '${(v * 100).round()}',
          // Hundredths, as the slider's own steps carry rounding errors.
          onChanged: (v) => c.setLook(c.photo!.look.withDot((v * 100).round() / 100), live: true),
          onChangeEnd: (_) => c.endLive(),
        ),
      ],
    ];
  }

  List<Widget> _stickerTurn() {
    final c = controller;
    final s = c.sticker!;
    return [
      LabeledSlider(
        label: 'Turn',
        value: s.rotation,
        min: -180,
        max: 180,
        step: 1,
        format: (v) => '${v.round()}°',
        onChanged: (v) => c.updateSticker((s) => s.copyWith(rotation: v.roundToDouble()), live: true),
        onChangeEnd: (_) => c.endLive(),
      ),
      LabeledSlider(
        label: 'Size',
        value: s.w,
        min: stickerMinW,
        max: stickerMaxW,
        format: (v) => '${(v * 100).round()}%',
        onChanged: (v) => c.updateSticker((s) => pinchSticker(s, v / s.w, 0), live: true),
        onChangeEnd: (_) => c.endLive(),
      ),
    ];
  }

  List<Widget> _draw() {
    final c = controller;
    final pen = c.pen;
    void set({StrokeTool? tool, String? color, double? width}) =>
        c.pen = DrawingPen(tool: tool ?? pen.tool, color: color ?? pen.color, width: width ?? pen.width);
    return [
      Segmented<StrokeTool?>(
        key: const Key('draw-tool'),
        label: 'Draw with',
        options: [for (final t in StrokeTool.values) SegOption(t, t.label), const SegOption(null, 'Eraser')],
        value: pen.tool,
        onChanged: (t) => t != null ? set(tool: t) : c.pen = DrawingPen(tool: null, color: pen.color, width: pen.width),
      ),
      _gap(10),
      // As high for the eraser, so the page under it stays where it is.
      Stack(children: [
        if (pen.tool == null) Text('Rub over a line to remove it.', style: zmNoteInk),
        Visibility.maintain(
          visible: pen.tool != null,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            LabeledSlider(
              label: 'Thickness',
              value: pen.width,
              min: DrawingPen.minWidth,
              max: DrawingPen.maxWidth,
              step: 0.001,
              format: (v) => '${(v * 1000).round()}',
              onChanged: (v) => set(width: (v * 1000).round() / 1000),
            ),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final color in penColors) _swatch(color, pen.color, (v) => set(color: v)),
            ]),
          ]),
        ),
      ]),
    ];
  }

  List<Widget> _crop() {
    final c = controller;
    final photo = c.photo!;
    final at = c.photoPosition();
    Widget axis(String label, double value, void Function(double) set) => LabeledSlider(
          label: label,
          value: value,
          min: 0,
          max: 100,
          step: 1,
          format: (v) => v.round() == 50 ? 'Centre' : '${v.round()}',
          onChanged: set,
          onChangeEnd: (_) => c.endLive(),
        );
    return [
      LabeledSlider(
        label: 'Zoom',
        value: photo.zoom,
        min: photoLimits.zoomMin,
        max: photoLimits.zoomMax,
        format: (x) => '${(x * 100).round()}%',
        onChanged: (x) => c.editPhoto((p) => p.copyWith(zoom: x), live: true),
        onChangeEnd: (_) => c.endLive(),
      ),
      if (at != null) ...[
        axis('Left to right', at.x, (v) => c.setPhotoPosition(x: v)),
        axis('Top to bottom', at.y, (v) => c.setPhotoPosition(y: v)),
      ],
      Row(children: [
        Expanded(child: _DpiLine(controller: c)),
        const SizedBox(width: 10),
        ZmButton(label: 'Start over', kind: ZmButtonKind.secondary, small: true, onPressed: c.resetPhoto),
      ]),
    ];
  }

  List<Widget> _fit(BuildContext context) {
    final c = controller;
    final page = c.item == null;
    final edges = page && c.canBleed;
    final bleed = page && c.bleeds;
    return [
      if (!bleed) ...[
        Text('The photo', style: zmLabel),
        _gap(6),
        Segmented<PhotoMode>(
          label: 'The photo',
          options: const [SegOption(PhotoMode.fill, 'Fills its space'), SegOption(PhotoMode.fit, 'Shows all of it')],
          value: c.photo!.mode,
          onChanged: c.setPhotoMode,
        ),
        if (edges) _gap(),
      ],
      if (edges) ...[
        Text('The page', style: zmLabel),
        _gap(6),
        _edges(),
        _gap(10),
        ZmButton(
          key: const Key('bleed-all'),
          label: 'Same for every page',
          kind: ZmButtonKind.secondary,
          small: true,
          onPressed: () {
            c.setFullBleed(bleed);
            _sayAbove(context, 'Done on every page.', action: 'Undo', onAction: c.undo);
          },
        ),
        if (bleed) ...[_gap(10), _bleedNote()],
      ],
    ];
  }

  Widget _edges() => Segmented<bool>(
        key: const Key('edges'),
        label: 'The page',
        options: const [SegOption(true, 'Full page'), SegOption(false, 'White border')],
        value: controller.zine.pageFullBleed(controller.selected),
        onChanged: controller.setPageBleed,
      );

  Widget _bleedNote() {
    final s = zinePageSize(controller.zine);
    final good = pixelsFor(s.widthMm, s.heightMm, printSettings.goodDpi);
    return Text(
      'Most home printers leave a thin white edge. Sharp prints need a photo of at least ${good.w} by ${good.h} pixels.',
      key: const Key('bleed-resolution'),
      style: zmNoteInk,
    );
  }

  Widget _align(BuildContext context) {
    final c = controller;
    final it = c.item;
    final usual = c.role == PageRole.back ? BlockAlign.center : BlockAlign.left;
    return Segmented<BlockAlign>(
      key: const Key('align'),
      label: 'Align',
      options: [
        const SegOption(BlockAlign.left, 'Left'),
        const SegOption(BlockAlign.center, 'Centre'),
        const SegOption(BlockAlign.right, 'Right'),
        if (it == null) const SegOption(BlockAlign.justify, 'Justify'),
      ],
      value: it?.align ?? c.page.textStyle?.align ?? usual,
      onChanged: (v) => it == null ? _refused(context, c.setTextAlign(v, usual)) : _set((i) => i.copyWith(align: v)),
    );
  }

  List<Widget> _titleStyle() => [
        Segmented<TitleStyle>(
          label: 'Title over the photo',
          options: const [SegOption(TitleStyle.label, 'Label'), SegOption(TitleStyle.outline, 'Outline'), SegOption(TitleStyle.white, 'Solid'), SegOption(TitleStyle.none, 'Hidden')],
          value: controller.zine.titleStyleOrDefault,
          onChanged: controller.setTitleStyle,
        ),
        if (controller.zine.titleStyleOrDefault case TitleStyle.outline || TitleStyle.white) ...[
          _gap(),
          Text('Title colour', style: zmLabel),
          _gap(6),
          Segmented<TitleInk?>(
            key: const Key('title-ink'),
            label: 'Title colour',
            options: const [SegOption(null, 'Auto'), SegOption(TitleInk.black, 'Black'), SegOption(TitleInk.white, 'White')],
            value: controller.zine.titleInkFixed == true ? controller.zine.titleInkOrDefault : null,
            onChanged: controller.setTitleInk,
          ),
        ],
      ];

  List<Widget> _place(PageItem it) => [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final slot in <ItemSlot?>[null, ...ItemSlot.presets])
            ZmChip(label: slot?.label ?? 'Free', selected: it.slot == slot, onPressed: () => controller.placeItem(slot)),
        ]),
        _gap(),
        Text('At the edge of the page', style: zmLabel),
        _gap(6),
        Segmented<bool>(
          key: const Key('item-bounds'),
          label: 'At the edge of the page',
          options: const [SegOption(false, 'Stays inside'), SegOption(true, 'Can go past it')],
          value: it.unbound,
          onChanged: controller.setItemUnbound,
        ),
      ];

  /// What the page holds.
  List<Widget> _layout() {
    final c = controller;
    final p = c.selected;
    final page = c.page;
    if (p == 1) {
      return [
        Text('Cover photo', style: zmLabel),
        _gap(6),
        _edges(),
        if (c.zine.pageFullBleed(1)) ...[_gap(), Text('Title over the photo', style: zmLabel), _gap(6), ..._titleStyle()],
      ];
    }
    if (p == c.zine.pageCount) {
      final now = c.role == PageRole.photo ? 'photo' : page.backMode.key;
      return [
        Segmented<String>(
          key: const Key('back-kind'),
          label: 'Back cover',
          options: const [SegOption('blank', 'Blank'), SegOption('text', 'Short line'), SegOption('photo', 'Photo')],
          value: now,
          onChanged: (v) {
            c.setPageKind(v == 'photo' ? PageRole.photo : PageRole.back);
            if (v != 'photo') c.setBackMode(BackMode.parse(v));
          },
        ),
        if (now == 'photo') ...[_gap(), _edges()],
      ];
    }
    final style = c.style;
    return [
      for (var i = 0; i < PageStyle.values.length; i += 4)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final s in PageStyle.values.skip(i).take(4)) ...[
                if (s != PageStyle.values[i]) const SizedBox(width: 8),
                Expanded(child: _StyleChoice(style: s, selected: s == style, onTap: () => c.setStyle(s))),
              ],
            ]),
          ),
        ),
      if (style == PageStyle.across) ...[_gap(10), Text('Keep faces away from the fold.', style: zmNoteInk)],
      if (style == PageStyle.words) ...[
        _gap(),
        Segmented<TextMode>(
          key: const Key('text-mode'),
          label: 'Words',
          options: const [SegOption(TextMode.caption, 'A caption'), SegOption(TextMode.full, 'A full page'), SegOption(TextMode.blank, 'Nothing')],
          value: page.textMode,
          onChanged: c.setTextMode,
        ),
        _gap(8),
        Text(
          switch (page.textMode) {
            TextMode.caption => 'A short line at the bottom of the page.',
            TextMode.full => 'Text starts large and shrinks to fit.',
            TextMode.blank => 'This page prints empty. Good for breathing room.',
          },
          style: zmNoteInk,
        ),
      ],
    ];
  }
}

/// What a page can hold, as a small picture and its name.
class _StyleChoice extends StatelessWidget {
  const _StyleChoice({required this.style, required this.selected, required this.onTap});

  final PageStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: selected,
        label: style.label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          key: Key('style-${style.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 2, vertical: selected ? 7 : 8),
            decoration: optionBox(selected),
            child: Column(children: [
              LayoutIcon(style.name, color: Zm.text),
              const SizedBox(height: 6),
              Text(style.label, textAlign: TextAlign.center, style: zmLabel.copyWith(fontSize: 13, height: 1.15)),
            ]),
          ),
        ),
      );
}

/// One look for every photo in the zine.
class _OneLook extends StatefulWidget {
  const _OneLook({required this.controller});
  final EditorController controller;

  @override
  State<_OneLook> createState() => _OneLookState();
}

class _OneLookState extends State<_OneLook> {
  LookSettings _look = const LookSettings(look: PhotoLook.riso);

  EditorController get c => widget.controller;

  String? get _example =>
      c.photo?.imageId ?? [for (final p in c.zine.pages) ...[p.photo, for (final it in p.items) it.photo]].nonNulls.firstOrNull?.imageId;

  @override
  Widget build(BuildContext context) {
    final n = c.photoCount;
    final photos = n == 1 ? '1 photo' : '$n photos';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Puts the same look on every photo. Single photos can still differ.', style: zmNoteInk),
      const SizedBox(height: 10),
      LookPicker(imageId: _example, value: _look, onChanged: (v) => setState(() => _look = v)),
      if (_look.look == PhotoLook.riso) ...[
        const SizedBox(height: 10),
        InkPicker(value: _look.inksOrDefault, onChanged: (i) => setState(() => _look = _look.withInks(i))),
      ],
      const SizedBox(height: 12),
      ZmButton(
        key: const Key('one-look-apply'),
        label: n == 1 ? 'Use on the photo' : 'Use on all $photos',
        wide: true,
        onPressed: n == 0
            ? null
            : () {
                c.setLookEverywhere(_look);
                _sayAbove(context, 'One look on $photos.', action: 'Undo', onAction: c.undo);
                c.openTray(null);
              },
      ),
    ]);
  }
}

/// How sharp the photo prints at its size now.
class _DpiLine extends StatelessWidget {
  const _DpiLine({required this.controller});
  final EditorController controller;

  @override
  Widget build(BuildContext context) {
    final dpi = controller.photoDpi;
    if (dpi == null) return const SizedBox.shrink();
    return Text(
      switch (dpiStatus(dpi)) {
        DpiStatus.ok => 'Prints sharp, ${dpi.round()} dots per inch.',
        _ => '${dpi.round()} dots per inch. Zoom out or use a larger photo.',
      },
      style: zmNoteInk.copyWith(color: dpiStatus(dpi) == DpiStatus.ok ? null : Zm.warnText),
    );
  }
}

/// One background for the whole zine, or another for the page being edited.
class _Background extends ConsumerStatefulWidget {
  const _Background({required this.controller});
  final EditorController controller;

  @override
  ConsumerState<_Background> createState() => _BackgroundState();
}

class _BackgroundState extends ConsumerState<_Background> {
  late bool _whole = widget.controller.tab == EditorTab.zine;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Segmented<bool>(
        key: const Key('background-scope'),
        label: 'For',
        options: [const SegOption(true, 'Whole zine'), SegOption(false, pageName(c.zine, c.selected))],
        value: _whole,
        onChanged: (v) => setState(() => _whole = v),
      ),
      const SizedBox(height: 14),
      if (_whole)
        ZineBackgroundSection(controller: c)
      else ...[
        Segmented<PageBackground>(
          label: 'Background for this page',
          options: [
            const SegOption(PageBackground.inherit, 'Same as zine'),
            for (final p in background.patterns.values) SegOption(PageBackground.parse(p.key.key), p.label),
          ],
          value: c.page.background,
          onChanged: c.setPageBackground,
        ),
        const SizedBox(height: 8),
        Text('The zine’s background is ${zineBackgroundSummary(c.zine).toLowerCase()}.', style: zmNoteInk),
      ],
    ]);
  }
}

class _FontGrid extends StatelessWidget {
  const _FontGrid({required this.value, required this.onChanged});

  final FontId value;
  final ValueChanged<FontId> onChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const gap = 8.0;
        final w = ((box.maxWidth - gap) / 2).floorToDouble();
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final f in FontId.values)
            Semantics(
              button: true,
              selected: f == value,
              label: f.label,
              excludeSemantics: true,
              onTap: () => onChanged(f),
              child: GestureDetector(
                key: Key('font-${f.key}'),
                onTap: () => onChanged(f),
                child: Container(
                  width: w,
                  constraints: const BoxConstraints(minHeight: 52),
                  alignment: Alignment.center,
                  decoration: optionBox(f == value, filled: true),
                  child: Text(
                    f.label,
                    style: TextStyle(
                      fontFamily: f.family,
                      fontSize: 18,
                      fontWeight: f == FontId.display ? FontWeight.w700 : FontWeight.w400,
                      color: f == value ? Zm.onSolid : Zm.text,
                    ),
                  ),
                ),
              ),
            ),
        ]);
      });
}

class _Swatch extends StatelessWidget {
  const _Swatch({super.key, required this.hex, required this.label, required this.selected, required this.onTap});

  final String hex;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        checked: selected,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: selected ? Zm.border : Colors.transparent, width: 3)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hexColor(hex),
                border: Border.all(color: Zm.optionBorder, width: Zm.borderWidth),
              ),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------- writing

class _ItemText extends StatefulWidget {
  const _ItemText({super.key, required this.controller});
  final EditorController controller;

  @override
  State<_ItemText> createState() => _ItemTextState();
}

class _ItemTextState extends State<_ItemText> {
  late final _text = TextEditingController(text: widget.controller.item?.text ?? '');

  @override
  void didUpdateWidget(_ItemText old) {
    super.didUpdateWidget(old);
    final stored = widget.controller.item?.text ?? '';
    // Undo and redo change the text under the field.
    if (stored != _text.text) _text.text = stored;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => m.TextField(
        key: const Key('item-text'),
        controller: _text,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        maxLength: textLimits.full,
        textCapitalization: TextCapitalization.sentences,
        style: zmBody.copyWith(fontSize: 19),
        decoration: zmFieldDecoration(hint: 'Write something'),
        onChanged: (v) {
          if (!widget.controller.setItemText(v)) _sayAbove(context, 'Some characters can’t be printed, so they were left out.');
        },
      );
}

/// The page's own words. Edits are refused once the page is full, and the
/// field follows undo and redo.
class _PageText extends StatefulWidget {
  const _PageText({required this.controller});
  final EditorController controller;

  @override
  State<_PageText> createState() => _PageTextState();
}

class _PageTextState extends State<_PageText> {
  late final TextField _field = c.wordsField(c.selected)!;
  late final _text = TextEditingController(text: c.textOf(_field));
  String? _note;
  Timer? _noteTimer;

  EditorController get c => widget.controller;

  (String, int, int) get _about => switch (_field) {
        TextField.title => ('Title on the cover', 1, textLimits.title),
        TextField.caption => ('A short line at the bottom of the page', 2, textLimits.caption),
        TextField.body => ('Write this page', 4, textLimits.full),
        TextField.backText => ('A date, a credit, a thank-you', 1, textLimits.back),
      };

  @override
  void didUpdateWidget(_PageText old) {
    super.didUpdateWidget(old);
    final model = c.textOf(_field);
    if (_text.text != model && !_text.value.composing.isValid) {
      _text.value = TextEditingValue(text: model, selection: TextSelection.collapsed(offset: model.length));
    }
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    _text.dispose();
    super.dispose();
  }

  void _say(String note) {
    setState(() => _note = note);
    _noteTimer?.cancel();
    _noteTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _note = null);
    });
  }

  void _changed(String v) {
    final r = c.setText(_field, v);
    final model = c.textOf(_field);
    if (r == TextEditResult.full) _say('That is all that fits on this page.');
    if (r == TextEditResult.charsRemoved) _say('Some characters can’t be printed, so they were left out.');
    if (_text.text != model) {
      final caret = (_text.selection.baseOffset - (v.length - model.length)).clamp(0, model.length);
      _text.value = TextEditingValue(text: model, selection: TextSelection.collapsed(offset: caret));
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final (hint, lines, limit) = _about;
    final n = _text.text.runes.length;
    final layout = pageTextLayout(c.zine, c.selected);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ValueListenableBuilder(valueListenable: _text, builder: (context, v, _) => _marks(v.selection)),
      const SizedBox(height: 8),
      m.TextField(
        key: Key('field-${_field.name}'),
        controller: _text,
        autofocus: true,
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 1,
        maxLength: limit,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        onChanged: _changed,
        textCapitalization: TextCapitalization.sentences,
        style: zmBody.copyWith(fontSize: 19),
        decoration: zmFieldDecoration(hint: hint),
      ),
      const SizedBox(height: 6),
      Row(children: [
        Expanded(
          child: Semantics(
            liveRegion: _note != null,
            child: Text(
              _note ??
                  (_field == TextField.body && layout != null
                      ? 'Prints at ${(layout.sizeMm * ptPerMm).toStringAsFixed(1)} pt.'
                      : 'Select words to style them.'),
              style: zmNoteInk.copyWith(color: _note == null ? null : Zm.link),
            ),
          ),
        ),
        Text('$n / $limit', style: zmNoteInk.copyWith(color: n >= limit * 0.9 ? Zm.near : null)),
      ]),
    ]);
  }

  /// Bold, italic and underline for the selection, or the word at the caret.
  Widget _marks(TextSelection selection) {
    final len = c.textOf(_field).length;
    final a = selection.isValid ? selection.start.clamp(0, len) : len;
    final b = selection.isValid ? selection.end.clamp(0, len) : len;
    Widget mark(MarkFlag flag, String letter, TextStyle look) {
      // Cover titles start bold, so a bold mark there means "not bold".
      final marked = c.hasTextMark(_field, a, b, flag);
      final on = flag == MarkFlag.bold && _field == TextField.title ? !marked : marked;
      void toggle() {
        if (!c.toggleTextMark(_field, a, b, flag)) _say('That is all that fits on this page.');
      }

      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Semantics(
          button: true,
          toggled: on,
          label: flag.name,
          excludeSemantics: true,
          onTap: toggle,
          // Not focusable, so the keyboard stays up.
          child: GestureDetector(
            key: Key('style-${_field.name}-${flag.name}'),
            onTap: toggle,
            child: Container(
              width: 50,
              height: 48,
              alignment: Alignment.center,
              decoration: optionBox(on, filled: true),
              child: Text(letter, style: TextStyle(fontFamily: 'Lora', fontSize: 20, color: on ? Zm.onSolid : Zm.text).merge(look)),
            ),
          ),
        ),
      );
    }

    return Row(children: [
      mark(MarkFlag.bold, 'B', const TextStyle(fontWeight: FontWeight.w700)),
      mark(MarkFlag.italic, 'I', const TextStyle(fontStyle: FontStyle.italic)),
      mark(MarkFlag.underline, 'U', const TextStyle(decoration: TextDecoration.underline)),
    ]);
  }
}
