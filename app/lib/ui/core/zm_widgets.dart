// Shared controls of the cutting mat look (Penpot page 16): buttons with a
// folded corner, square option tiles, sheets of paper, dialogs and toasts.

import 'package:flutter/material.dart';

import 'theme.dart';
import 'zm_icons.dart';

/// An icon with a 48 px touch area. It sits on the mat, or on paper with [ink].
class ZmIconButton extends StatelessWidget {
  const ZmIconButton({super.key, required this.icon, required this.label, this.onPressed, this.ink = false, this.size = 48, this.color});

  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final bool ink;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        enabled: onPressed != null,
        onTap: onPressed,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: Opacity(
            opacity: onPressed == null ? 0.38 : 1,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onPressed,
                child: SizedBox(
                  width: size,
                  height: 48,
                  child: Center(child: ZmIcon(icon, size: 24, color: color ?? (ink ? Zm.text : Zm.onMat))),
                ),
              ),
            ),
          ),
        ),
      );
}

/// A square button on the mat holding one icon.
class RoundFab extends StatelessWidget {
  const RoundFab({super.key, required this.icon, required this.label, this.onPressed});

  final String icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Zm.matDeep,
        child: SizedBox(height: 56, child: Center(child: ZmIconButton(icon: icon, label: label, size: 56, onPressed: onPressed))),
      );
}

enum ZmButtonKind { primary, secondary, dark, danger, onDesk }

/// The one main action of a screen is [ZmButtonKind.primary], a sheet with a
/// folded corner. Everything else is an outline: [ZmButtonKind.secondary] on
/// paper, [ZmButtonKind.onDesk] on the mat.
class ZmButton extends StatelessWidget {
  const ZmButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.kind = ZmButtonKind.primary,
    this.small = false,
    this.wide = false,
  });

  final String label;
  final String? icon;
  final VoidCallback? onPressed;
  final ZmButtonKind kind;
  final bool small;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final off = onPressed == null;
    final folded = kind == ZmButtonKind.primary || kind == ZmButtonKind.dark || kind == ZmButtonKind.danger;
    final fg = switch (kind) {
      _ when off && folded => Zm.disabled,
      ZmButtonKind.primary => Zm.onAction,
      ZmButtonKind.dark => Zm.onSolid,
      ZmButtonKind.danger => Zm.onDanger,
      ZmButtonKind.secondary => Zm.text,
      ZmButtonKind.onDesk => Zm.onMat,
    };
    final (bg, fold) = switch (kind) {
      _ when off => (Zm.disabledBg, Zm.subtle),
      ZmButtonKind.primary => (Zm.action, Zm.actionFold),
      ZmButtonKind.danger => (Zm.danger, Zm.solidFold),
      _ => (Zm.solid, Zm.solidFold),
    };
    final content = Row(
      mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[ZmIcon(icon!, size: 20, color: fg), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: Zm.font,
              fontWeight: folded ? FontWeight.w700 : FontWeight.w600,
              fontSize: folded ? (small ? 17 : 19) : 16,
              height: 1.15,
              color: fg,
            ),
          ),
        ),
      ],
    );
    final button = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onPressed,
        child: Container(
          constraints: BoxConstraints(minHeight: small ? 48 : 56),
          padding: EdgeInsets.symmetric(horizontal: folded ? (small ? 20 : 24) : 14, vertical: 8),
          alignment: wide ? Alignment.center : null,
          child: wide ? content : Center(widthFactor: 1, heightFactor: 1, child: content),
        ),
      ),
    );
    if (folded) return CustomPaint(painter: FoldedCorner(color: bg, fold: fold), child: ClipPath(clipper: const _FoldClip(15), child: button));
    return Opacity(
      opacity: off ? 0.45 : 1,
      child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: fg, width: Zm.borderWidth)), child: button),
    );
  }
}

class _FoldClip extends CustomClipper<Path> {
  const _FoldClip(this.size);
  final double size;

  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width - size, 0)
    ..lineTo(s.width, size)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_FoldClip old) => old.size != size;
}

/// Underlined text button.
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, required this.onPressed, this.color});

  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Center(
            widthFactor: 1,
            heightFactor: 1,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: Zm.font,
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: color ?? Zm.link,
                decoration: TextDecoration.underline,
                decorationColor: color ?? Zm.link,
              ),
            ),
          ),
        ),
      );
}

/// An action under the zine in front: an icon with its name below.
class ZmPill extends StatelessWidget {
  const ZmPill({super.key, required this.label, required this.icon, required this.onPressed, this.tooltip});

  final String label;
  final String icon;
  final String? tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: tooltip ?? label,
        onTap: onPressed,
        excludeSemantics: true,
        child: Tooltip(
          message: tooltip ?? label,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onPressed,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 76, minHeight: 60),
                child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                  ZmIcon(icon, size: 24, color: Zm.onMat),
                  const SizedBox(height: 5),
                  Text(label, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 15, height: 1.1, color: Zm.onMat)),
                ]),
              ),
            ),
          ),
        ),
      );
}

/// Outline and fill of a picked or unpicked option on paper.
BoxDecoration optionBox(bool on, {bool filled = false}) => BoxDecoration(
      color: on ? (filled ? Zm.solid : Zm.accentSoft) : Zm.raised,
      border: Border.all(color: on ? Zm.border : Zm.optionBorder, width: on && !filled ? 3 : Zm.borderWidth),
    );

/// Choice chip on paper.
class ZmChip extends StatelessWidget {
  const ZmChip({super.key, required this.label, required this.selected, required this.onPressed, this.sub, this.leading, this.onMat = false});

  final String label;
  final String? sub;
  final bool selected;
  final Widget? leading;

  /// Lies on the mat: the chosen one takes the main colour, outlined so it
  /// stands out in every look.
  final bool onMat;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final lit = selected && onMat;
    final fg = lit ? Zm.onAction : (selected ? Zm.onSolid : Zm.text);
    return Semantics(
      button: true,
      selected: selected,
      label: [label, ?sub].join(', '),
      onTap: onPressed,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: lit ? BoxDecoration(color: Zm.action, border: Border.all(color: Zm.onMat, width: 3)) : optionBox(selected, filled: true),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Flexible(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 16, height: 1.15, color: fg)),
                    if (sub != null) Text(sub!, style: TextStyle(fontFamily: Zm.font, fontSize: 14, height: 1.2, color: fg)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class SegOption<T> {
  const SegOption(this.value, this.label, {this.icon});
  final T value;
  final String label;
  final String? icon;
}

/// One row of choices in a shared outline; the picked one is solid.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged, this.label});

  final List<SegOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        container: true,
        explicitChildNodes: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: Zm.raised, border: Border.all(color: Zm.border, width: Zm.borderWidth)),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, o) in options.indexed)
                Expanded(
                  child: Semantics(
                    inMutuallyExclusiveGroup: true,
                    checked: o.value == value,
                    button: true,
                    label: o.label,
                    onTap: () => onChanged(o.value),
                    excludeSemantics: true,
                    child: Container(
                      decoration: BoxDecoration(
                        color: o.value == value ? Zm.solid : null,
                        border: i == 0 ? null : Border(left: BorderSide(color: Zm.border, width: Zm.borderWidth)),
                      ),
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          onTap: () => onChanged(o.value),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                            child: Center(
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                if (o.icon != null) ...[
                                  ZmIcon(o.icon!, size: 18, color: o.value == value ? Zm.onSolid : Zm.text),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: Text(
                                    o.label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontFamily: Zm.font,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                      height: 1.1,
                                      color: o.value == value ? Zm.onSolid : Zm.text,
                                    ),
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
}

/// A label with its value above a slider.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.format,
    required this.onChanged,
    this.onChangeEnd,
    this.step,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final double? step;
  final String Function(double) format;
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(label, style: zmLabel)),
          Text(format(value), style: zmLabel.copyWith(fontWeight: FontWeight.w500)),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: Zm.solid,
            inactiveTrackColor: Zm.subtle,
            thumbColor: Zm.solid,
            overlayColor: Zm.text.withValues(alpha: 0.08),
            trackHeight: 5,
            trackShape: const RectangularSliderTrackShape(),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 11, elevation: 0, pressedElevation: 0),
            tickMarkShape: SliderTickMarkShape.noTickMark,
          ),
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            divisions: step == null ? null : ((max - min) / step!).round(),
            semanticFormatterCallback: (v) => '$label, ${format(v)}',
            onChanged: onChanged,
            onChangeEnd: onChangeEnd,
          ),
        ),
      ]);
}

/// A row in a sheet's list. [note] is the current value, at the end.
class ListItem extends StatelessWidget {
  const ListItem({super.key, required this.icon, required this.title, this.sub, this.note, this.onTap, this.danger = false});

  final String icon;
  final String title;
  final String? sub;
  final String? note;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? Zm.link : Zm.text;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Zm.subtle, width: Zm.borderWidth))),
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(children: [
            ZmIcon(icon, size: 24, color: color),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: zmItemTitle.copyWith(fontSize: 18, color: color)),
                if (sub != null) Text(sub!, style: zmItemSub),
              ]),
            ),
            if (note != null) ...[const SizedBox(width: 10), Text(note!, style: zmItemSub)],
          ]),
        ),
      ),
    );
  }
}

/// A tool in the editor's drawer: an outlined square with an icon and a name.
class ToolTile extends StatelessWidget {
  const ToolTile({super.key, required this.icon, required this.label, required this.onTap, this.semantics});

  final String icon;
  final String label;
  final String? semantics;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        label: semantics ?? label,
        onTap: onTap,
        excludeSemantics: true,
        child: Opacity(
          opacity: onTap == null ? 0.38 : 1,
          child: DecoratedBox(
            decoration: optionBox(false),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: onTap,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 72),
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                    ZmIcon(icon, size: 24, color: Zm.text),
                    const SizedBox(height: 7),
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 14, height: 1.1, color: Zm.text),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// A card to pick: icon or picture, a name and a line about it.
class OptionCard extends StatelessWidget {
  const OptionCard({super.key, required this.title, required this.text, required this.selected, required this.onTap, this.icon, this.leading});

  final String title;
  final String text;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final words = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, style: zmItemTitle.copyWith(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 3),
      Text(text, style: zmItemSub),
    ]);
    return Semantics(
      button: true,
      selected: selected,
      label: '$title. $text',
      onTap: onTap,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: optionBox(selected),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: leading != null
                  ? Row(children: [leading!, const SizedBox(width: 14), Expanded(child: words)])
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (icon != null) ...[ZmIcon(icon!, size: 24, color: Zm.text), const SizedBox(height: 10)],
                      words,
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A setting on paper that is on or off, with a line about it.
class ZmSwitchRow extends StatelessWidget {
  const ZmSwitchRow({super.key, required this.title, required this.note, required this.value, required this.onChanged, this.icon});

  final String title;
  final String note;
  final bool value;

  /// Null when it can't be changed here.
  final ValueChanged<bool>? onChanged;
  final String? icon;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        secondary: icon == null ? null : ZmIcon(icon!, size: 24, color: Zm.text),
        title: Text(title, style: zmLabel),
        subtitle: Text(note, style: zmNoteInk),
        thumbColor: WidgetStatePropertyAll(value ? Zm.onAction : Zm.text2),
        trackColor: WidgetStatePropertyAll(value ? Zm.action : Zm.sunken),
        trackOutlineColor: WidgetStatePropertyAll(value ? Zm.action : Zm.text2),
        value: value,
        onChanged: onChanged,
      );
}

/// Screen title row on the mat, with the way back.
class ZmHeader extends StatelessWidget {
  const ZmHeader({super.key, required this.title, this.sub, this.actions = const [], this.onBack});

  final String title;
  final String? sub;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(children: [
            ZmIconButton(icon: 'back', label: 'Back', onPressed: onBack ?? () => Navigator.of(context).maybePop()),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: zmTitle),
                if (sub != null) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: zmSub),
              ]),
            ),
            ...actions,
          ]),
        ),
      );
}

/// A header on the mat, a sheet of paper that scrolls, and an optional bar
/// with the main action.
class ZmPaperScreen extends StatelessWidget {
  const ZmPaperScreen({super.key, required this.title, this.sub, this.actions = const [], required this.children, this.bar});

  final String title;
  final String? sub;
  final List<Widget> actions;
  final List<Widget> children;
  final Widget? bar;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ZmBackground(
          child: Column(children: [
            SafeArea(bottom: false, child: ZmHeader(title: title, sub: sub, actions: actions)),
            Expanded(
              child: DecoratedBox(
                decoration: Zm.panelBox(),
                child: ListView(
                  padding: EdgeInsets.fromLTRB(18, 22, 18, 24 + (bar == null ? MediaQuery.paddingOf(context).bottom : 0)),
                  children: children,
                ),
              ),
            ),
            if (bar != null) ZmBar(child: bar!),
          ]),
        ),
      );
}

/// The strip at the bottom of a paper screen.
class ZmBar extends StatelessWidget {
  const ZmBar({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: Zm.surface, border: Border(top: BorderSide(color: Zm.subtle, width: Zm.borderWidth))),
        padding: EdgeInsets.fromLTRB(18, 12, 18, 12 + MediaQuery.paddingOf(context).bottom),
        child: child,
      );
}

/// A sheet of paper that slides up from the bottom.
Future<T?> showZmSheet<T>(BuildContext context, {required String title, String? sub, required WidgetBuilder builder}) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      barrierColor: Zm.shadow.withValues(alpha: 0.6),
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        child: CustomPaint(
          painter: FoldedCorner(color: Zm.surface, fold: Zm.solidFold, size: 26, edge: Zm.night ? Zm.optionBorder : null),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(top: 10, bottom: 8), color: Zm.optionBorder)),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 26, 8),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: zmH1),
                    if (sub != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(sub, style: zmNoteInk)),
                  ]),
                ),
                ZmIconButton(icon: 'close', label: 'Close', ink: true, onPressed: () => Navigator.of(ctx).pop()),
              ]),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(18, 0, 18, 18 + MediaQuery.viewInsetsOf(ctx).bottom + MediaQuery.viewPaddingOf(ctx).bottom),
                child: DefaultTextStyle(style: zmBody, child: builder(ctx)),
              ),
            ),
          ]),
        ),
      ),
    );

/// A short message near the bottom, [above] the screen's main button.
/// [action] adds a button, such as Undo.
void toast(BuildContext context, String message, {bool error = false, String? action, VoidCallback? onAction, double above = 92}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message, style: error ? TextStyle(color: Zm.onDanger) : null),
      backgroundColor: error ? Zm.danger : null,
      duration: Duration(milliseconds: action == null ? 3200 : 8000),
      persist: false,
      margin: EdgeInsets.fromLTRB(14, 0, 14, above),
      action: action == null ? null : SnackBarAction(label: action, onPressed: onAction ?? () {}),
    ));
}

Future<bool> confirmDialog(BuildContext context,
    {required String title, required String message, String confirmLabel = 'OK', String cancelLabel = 'Cancel', bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: zmH1),
      content: Text(message, style: zmBody),
      actions: [
        LinkButton(label: cancelLabel, color: Zm.text, onPressed: () => Navigator.pop(ctx, false)),
        ZmButton(label: confirmLabel, kind: danger ? ZmButtonKind.dark : ZmButtonKind.primary, small: true, onPressed: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  return ok ?? false;
}

Future<String?> promptDialog(BuildContext context,
        {required String title, required String label, String value = '', int maxLength = 60, String confirmLabel = 'Save'}) =>
    showDialog<String>(
      context: context,
      builder: (ctx) => _PromptDialog(title: title, label: label, value: value, maxLength: maxLength, confirmLabel: confirmLabel),
    );

// The dialog owns its controller so it is disposed with the dialog, after
// the closing animation (disposing it when the future completed left the
// still-animating TextField holding a disposed controller).
class _PromptDialog extends StatefulWidget {
  const _PromptDialog({required this.title, required this.label, required this.value, required this.maxLength, required this.confirmLabel});
  final String title, label, value, confirmLabel;
  final int maxLength;

  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.value)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.value.length);
  bool _closed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _close([String? value]) {
    if (_closed) return;
    _closed = true;
    Navigator.pop(context, value);
  }

  void _done() {
    final v = _controller.text.trim();
    _close(v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title, style: zmH1),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: widget.maxLength,
          onSubmitted: (_) => _done(),
          style: zmField,
          decoration: zmFieldDecoration(label: widget.label),
        ),
        actions: [
          LinkButton(label: 'Cancel', color: Zm.text, onPressed: _close),
          ZmButton(label: widget.confirmLabel, small: true, onPressed: _done),
        ],
      );
}

TextStyle get zmField => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 19, color: Zm.text);

InputDecoration zmFieldDecoration({String? label, String? hint}) => InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Zm.raised,
      counterText: '',
      labelStyle: TextStyle(color: Zm.text2),
      floatingLabelStyle: TextStyle(color: Zm.text2, fontWeight: FontWeight.w600),
      hintStyle: TextStyle(color: Zm.text2, fontWeight: FontWeight.w500),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: Zm.border, width: Zm.borderWidth)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.zero, borderSide: BorderSide(color: Zm.focusSheet, width: 3)),
    );

/// Small lemon tag.
class ZmTag extends StatelessWidget {
  const ZmTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
        color: Zm.lemon,
        child: Text(text, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 14, height: 1.1, color: Zm.onLemon)),
      );
}

/// Am-aa-Zine, with the wide middle.
class ZmLogo extends StatelessWidget {
  const ZmLogo({super.key});

  @override
  Widget build(BuildContext context) {
    TextStyle s(String family) => TextStyle(fontFamily: family, fontWeight: FontWeight.w800, fontSize: 29, height: 1, color: Zm.onMat);
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Am', style: s('AnekLatinNarrow')),
        TextSpan(text: 'aa', style: s('AnekLatinWide')),
        TextSpan(text: 'Zine', style: s('AnekLatinNarrow')),
      ]),
      semanticsLabel: 'AmaaZine',
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
    );
  }
}
