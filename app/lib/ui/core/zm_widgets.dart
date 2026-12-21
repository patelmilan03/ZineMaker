// Shared controls, after the demo's ui/dom.js and app.css: round buttons,
// chips, segmented switches, sliders, sheets, dialogs and toasts.

import 'package:flutter/material.dart';

import 'theme.dart';
import 'zm_icons.dart';

/// Which theme colour a round button takes: none, the primary or the secondary.
enum RoundFabTone { plain, primary, secondary }

/// Round button (the demo's `.fab`), 48 px.
class RoundFab extends StatelessWidget {
  const RoundFab({super.key, required this.icon, required this.label, this.onPressed, this.size = 48, this.tone = RoundFabTone.plain});

  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final double size;
  final RoundFabTone tone;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        enabled: onPressed != null,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: Opacity(
            opacity: onPressed == null ? 0.45 : 1,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (tone) {
                  RoundFabTone.primary => Zm.action,
                  RoundFabTone.secondary => Zm.action2,
                  RoundFabTone.plain => Zm.fab,
                },
                border: Border.all(color: Zm.border, width: Zm.borderWidth),
                boxShadow: Zm.shadowSm,
              ),
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onPressed,
                  child: Center(
                    child: ZmIcon(icon,
                        color: switch (tone) {
                          RoundFabTone.primary => Zm.onAction,
                          RoundFabTone.secondary => Zm.onAction2,
                          RoundFabTone.plain => Zm.ink,
                        }),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Glass round button on the desk (`.icon-btn`); [ink] = on a light surface.
class ZmIconButton extends StatelessWidget {
  const ZmIconButton({super.key, required this.icon, required this.label, this.onPressed, this.ink = false, this.size = 44});

  final String icon;
  final String label;
  final VoidCallback? onPressed;
  final bool ink;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        enabled: onPressed != null,
        excludeSemantics: true,
        child: Tooltip(
          message: label,
          child: Opacity(
            opacity: onPressed == null ? 0.4 : 1,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ink ? Zm.surface2 : Zm.glass,
                border: Border.all(color: Zm.border, width: Zm.borderWidth),
                boxShadow: ink || onPressed == null ? null : Zm.shadowSm,
              ),
              child: Material(
                type: MaterialType.transparency,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onPressed,
                  child: Center(child: ZmIcon(icon, color: ink ? Zm.ink : Zm.onBg)),
                ),
              ),
            ),
          ),
        ),
      );
}

enum ZmButtonKind { primary, secondary, light, danger, onDesk }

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
    final (bg, fg) = switch (kind) {
      ZmButtonKind.primary => (Zm.action, Zm.onAction),
      ZmButtonKind.secondary => (Zm.action2, Zm.onAction2),
      ZmButtonKind.light => (Zm.fab, Zm.text),
      ZmButtonKind.danger => (Zm.danger, Colors.white),
      ZmButtonKind.onDesk => (Zm.surface, Zm.text),
    };
    final off = onPressed == null;
    final child = Row(
      mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[ZmIcon(icon!, size: 18, color: off ? Zm.disabled : fg), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: Zm.head, fontWeight: FontWeight.w700, fontSize: small ? 15 : 17, color: off ? Zm.disabled : fg),
          ),
        ),
      ],
    );
    return Container(
        constraints: BoxConstraints(minHeight: small ? 44 : 58),
        decoration: BoxDecoration(
          color: off ? Zm.surface2 : bg,
          borderRadius: BorderRadius.circular(Zm.radius),
          border: Border.all(color: off ? Zm.disabled : Zm.border, width: Zm.borderWidth),
          boxShadow: off ? null : (small ? Zm.shadowSm : Zm.shadowMd),
        ),
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(13),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: Padding(padding: EdgeInsets.symmetric(horizontal: small ? 16 : 24, vertical: 10), child: child),
          ),
        ),
      );
  }
}

/// Underlined text button (`.link-btn`).
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, required this.onPressed, this.color});

  final String label;
  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: Zm.font,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: color ?? Zm.accent,
              decoration: TextDecoration.underline,
              decorationColor: color ?? Zm.accent,
            ),
          ),
        ),
      );
}

/// Rounded pill on the desk (`.pill`), [primary] = light.
class ZmPill extends StatelessWidget {
  const ZmPill({super.key, required this.label, required this.icon, required this.onPressed, this.primary = false});

  final String label;
  final String icon;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Zm.onAction : Zm.onBg;
    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      decoration: BoxDecoration(
        color: primary ? Zm.action : Zm.glass,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Zm.border, width: Zm.borderWidth),
        boxShadow: Zm.shadowSm,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ZmIcon(icon, size: 18, color: fg),
              const SizedBox(width: 8),
              Text(label, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 15, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Choice chip (`.chip`). [onLight] draws it for a light panel.
class ZmChip extends StatelessWidget {
  const ZmChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onPressed,
    this.sub,
    this.locked = false,
    this.lockShown = false,
    this.leading,
    this.onLight = false,
  });

  final String label;
  final String? sub;
  final bool selected;
  final bool locked; // feature not allowed now: dimmed
  final bool lockShown; // Pro feature not unlocked yet: lock icon
  final Widget? leading;
  final bool onLight;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Zm.onAction : Zm.text;
    final bg = selected
        ? Zm.action
        : onLight
            ? Zm.surface2
            : Zm.raised;
    final border = Zm.border;
    return Semantics(
      button: true,
      selected: selected,
      label: [label, ?sub, if (lockShown) 'Pro'].join(', '),
      excludeSemantics: true,
      child: Opacity(
        opacity: locked ? 0.78 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(sub == null ? 22 : 16),
            border: Border.all(color: border, width: Zm.borderWidth),
            boxShadow: selected ? Zm.shadowSm : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.circular(sub == null ? 22 : 16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 8)],
                  Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(label, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 15, color: fg)),
                    if (sub != null)
                      Text(sub!,
                          style: TextStyle(
                              fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 12, color: fg.withValues(alpha: 0.85))),
                  ]),
                  if (lockShown) ...[const SizedBox(width: 8), ZmIcon('lock', size: 14, color: fg)],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SegOption<T> {
  const SegOption(this.value, this.label, {this.icon, this.locked = false});
  final T value;
  final String label;
  final String? icon;
  final bool locked;
}

/// Segmented switch on a light surface (`.seg`).
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.options, required this.value, required this.onChanged, this.small = false, this.label});

  final List<SegOption<T>> options;
  final T value;
  final ValueChanged<T> onChanged;
  final bool small;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        container: true,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Zm.surface2,
            borderRadius: BorderRadius.circular(Zm.radius),
            border: Border.all(color: Zm.border, width: Zm.borderWidth),
          ),
          child: Row(children: [
            for (final o in options)
              Expanded(
                child: Semantics(
                  inMutuallyExclusiveGroup: true,
                  checked: o.value == value,
                  button: true,
                  label: o.label,
                  excludeSemantics: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(o.value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      constraints: BoxConstraints(minHeight: small ? 40 : 44),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: o.value == value ? Zm.action : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                        border: o.value == value ? Border.all(color: Zm.border, width: 2) : null,
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (o.icon != null) ...[
                          ZmIcon(o.icon!, size: 18, color: o.value == value ? Zm.onAction : Zm.ink2),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            o.label,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontFamily: Zm.font,
                              fontWeight: FontWeight.w800,
                              fontSize: small ? 14 : 15,
                              color: o.value == value ? Zm.onAction : Zm.ink2,
                            ),
                          ),
                        ),
                        if (o.locked) ...[const SizedBox(width: 4), ZmIcon('lock', size: 13, color: Zm.ink2)],
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Label, slider and value on one row (`.slider-row`).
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
  Widget build(BuildContext context) => Row(children: [
        SizedBox(width: 82, child: Text(label, style: zmLabel)),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Zm.action,
              inactiveTrackColor: Zm.surface3,
              thumbColor: Zm.raised,
              overlayColor: Zm.ink.withValues(alpha: 0.08),
              trackHeight: 6,
              thumbShape: const _RingThumb(),
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: step == null ? null : ((max - min) / step!).round(),
              label: label,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ),
        SizedBox(
          width: 56,
          child: Text(format(value),
              textAlign: TextAlign.right,
              style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: Zm.ink2)),
        ),
      ]);
}

class _RingThumb extends SliderComponentShape {
  const _RingThumb();

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(24, 24);

  @override
  void paint(PaintingContext context, Offset center,
      {required Animation<double> activationAnimation,
      required Animation<double> enableAnimation,
      required bool isDiscrete,
      required TextPainter labelPainter,
      required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required TextDirection textDirection,
      required double value,
      required double textScaleFactor,
      required Size sizeWithOverflow}) {
    final c = context.canvas;
    c.drawCircle(center + const Offset(2, 2), 12, Paint()..color = Zm.shadow);
    c.drawCircle(center, 12, Paint()..color = Zm.raised);
    c.drawCircle(center, 11, Paint()..color = Zm.border..style = PaintingStyle.stroke..strokeWidth = 3);
  }
}

/// A row in a sheet's list (`.list-item`).
class ListItem extends StatelessWidget {
  const ListItem({super.key, required this.icon, required this.title, this.sub, this.onTap, this.trailing});

  final String icon;
  final String title;
  final String? sub;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Zm.surface2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Zm.border, width: 2),
                ),
                child: Center(child: ZmIcon(icon, size: 20, color: Zm.ink)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: zmItemTitle),
                  if (sub != null) Text(sub!, style: zmItemSub),
                ]),
              ),
              ?trailing,
            ]),
          ),
        ),
      );
}

/// Bottom sheet with a title and close button (`openSheet`).
Future<T?> showZmSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        decoration: BoxDecoration(
          color: Zm.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: Zm.border, width: Zm.borderWidth),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(top: 10, bottom: 6),
              decoration: BoxDecoration(color: Zm.border, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
            child: Row(children: [
              Expanded(
                child: Text(title,
                    style: TextStyle(fontFamily: Zm.head, fontWeight: FontWeight.w700, fontSize: 22, color: Zm.ink)),
              ),
              ZmIconButton(icon: 'close', label: 'Close', ink: true, onPressed: () => Navigator.of(ctx).pop()),
            ]),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
              child: DefaultTextStyle(style: zmItemTitle, child: builder(ctx)),
            ),
          ),
        ]),
      ),
    );

void toast(BuildContext context, String message, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  if (m == null) return;
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Zm.danger : Zm.ink,
      duration: const Duration(milliseconds: 2600),
    ));
}

Future<bool> confirmDialog(BuildContext context,
    {required String title, required String message, String confirmLabel = 'OK', bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Zm.surface,
      title: Text(title, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, color: Zm.ink)),
      content: Text(message, style: zmItemSub.copyWith(fontSize: 15)),
      actions: [
        ZmButton(label: 'Cancel', kind: ZmButtonKind.secondary, small: true, onPressed: () => Navigator.pop(ctx, false)),
        ZmButton(
          label: confirmLabel,
          kind: danger ? ZmButtonKind.danger : ZmButtonKind.primary,
          small: true,
          onPressed: () => Navigator.pop(ctx, true),
        ),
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
  late final TextEditingController _controller = TextEditingController(text: widget.value);
  bool _closed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _done() {
    if (_closed) return;
    _closed = true;
    final v = _controller.text.trim();
    Navigator.pop(context, v.isEmpty ? null : v);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: Zm.surface,
        title: Text(widget.title, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, color: Zm.ink)),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: widget.maxLength,
          onSubmitted: (_) => _done(),
          style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, color: Zm.ink),
          decoration: zmFieldDecoration(label: widget.label),
        ),
        actions: [
          ZmButton(
              label: 'Cancel',
              kind: ZmButtonKind.secondary,
              small: true,
              onPressed: () {
                if (_closed) return;
                _closed = true;
                Navigator.pop(context);
              }),
          ZmButton(label: widget.confirmLabel, small: true, onPressed: _done),
        ],
      );
}

InputDecoration zmFieldDecoration({String? label, String? hint, bool onDesk = false}) => InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: Zm.raised,
      counterText: '',
      hintStyle: TextStyle(color: Zm.disabled, fontWeight: FontWeight.w600),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Zm.radius),
        borderSide: BorderSide(color: Zm.border, width: Zm.borderWidth),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Zm.radius),
        borderSide: BorderSide(color: Zm.action2, width: Zm.borderWidth),
      ),
    );

/// Small coloured tag (`.tag`).
class ZmTag extends StatelessWidget {
  const ZmTag(this.text, {super.key, this.soon = false});
  final String text;
  final bool soon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: soon ? Zm.accentSoft : Zm.action,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Zm.border, width: 2),
        ),
        child: Text(text,
            style: TextStyle(
                fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 12, color: soon ? Zm.accentInk : Zm.onAction)),
      );
}

/// "Your photos stay on this device" line (`.privacy`).
class PrivacyLine extends StatelessWidget {
  const PrivacyLine(this.text, {super.key, this.dark = false});
  final String text;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final c = dark ? Zm.ink2 : Zm.onBg2;
    return Row(mainAxisAlignment: dark ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
      ZmIcon('shield', size: 16, color: c),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 13, color: c))),
    ]);
  }
}
