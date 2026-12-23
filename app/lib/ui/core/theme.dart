// AmaaZine look (Penpot file amaazine, DESIGN.md): off-white paper with a dot
// grid, 3px ink outlines, hard offset shadows, Rubik for headlines and Plus
// Jakarta Sans for text. Colours come from the current palette (palette.dart),
// so every screen follows the theme the person picked. The old slot names
// (onBg, glass, surface2 ...) are kept and mapped onto the palette, so screens
// written for the first look still read correctly.

import 'package:flutter/material.dart';

import 'palette.dart';

export 'palette.dart' show ZmFixed;

abstract final class Zm {
  /// The palette in use. Change it with [use]; never assign directly.
  static ZmPalette palette = zmPaletteById('lime');

  /// Notifies when the palette changes (the app root rebuilds on it).
  static final ValueNotifier<ZmPalette> listenable = ValueNotifier<ZmPalette>(palette);

  static void use(ZmPalette p) {
    palette = p;
    listenable.value = p;
  }

  // Theme slots.
  static Color get paper => palette.paper;
  static Color get dot => palette.dot;
  static Color get panel => palette.surface;
  static Color get raised => palette.surfaceRaised;
  static Color get sunken => palette.sunken;
  static Color get subtle => palette.subtle;
  static Color get text => palette.text;
  static Color get text2 => palette.text2;
  static Color get border => palette.border;
  static Color get disabled => palette.disabled;
  static Color get shadow => palette.shadow;
  static Color get action => palette.action;
  static Color get onAction => palette.onAction;
  static Color get action2 => palette.action2;
  static Color get onAction2 => palette.onAction2;
  static Color get accentColor => palette.accent;
  static Color get accentSoft => palette.accentSoft;
  static Color get accentInk => palette.accentInk;

  // Names from the first look, mapped onto the slots above.
  static Color get bgA => palette.paper;
  static Color get bgB => palette.paper;
  static Color get bgC => palette.paper;
  static Color get onBg => palette.text;
  static Color get onBg2 => palette.text2;
  static Color get glass => palette.surface;
  static Color get glassLine => palette.border;
  static Color get surface => palette.surface;
  static Color get surface2 => palette.sunken;
  static Color get surface3 => palette.subtle;
  static Color get ink => palette.text;
  static Color get ink2 => palette.text2;
  static Color get line => palette.subtle;
  static Color get warn => palette.accent;
  static Color get warnInk => palette.text;
  static Color get fab => palette.surfaceRaised;
  static Color get accent => palette.link;
  static Color get near => palette.accentInk;

  static Color get danger => palette.danger;
  static Color get cut => palette.link;

  static const font = 'PlusJakartaSans';
  static const head = 'Rubik';
  static const printFont = 'Courier Prime';

  static const borderWidth = 3.0;
  static const radius = 16.0;

  /// Hard offset shadows, no blur (2, 4 and 6 px).
  static List<BoxShadow> get shadowSm => [BoxShadow(color: palette.shadow, offset: const Offset(2, 2))];
  static List<BoxShadow> get shadowMd => [BoxShadow(color: palette.shadow, offset: const Offset(4, 4))];
  static List<BoxShadow> get shadowLg => [BoxShadow(color: palette.shadow, offset: const Offset(6, 6))];
  static List<BoxShadow> get fabShadow => shadowSm;

  static const motion = Duration(milliseconds: 220);
  static const ease = Cubic(0.3, 0.1, 0.2, 1);
}

ThemeData zmTheme() {
  final p = Zm.palette;
  final base = ThemeData(
    useMaterial3: true,
    brightness: p.dark ? Brightness.dark : Brightness.light,
    fontFamily: Zm.font,
    colorScheme: ColorScheme.fromSeed(
      seedColor: p.action,
      brightness: p.dark ? Brightness.dark : Brightness.light,
      primary: p.action,
      onPrimary: p.onAction,
      surface: p.surface,
    ),
    scaffoldBackgroundColor: p.paper,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text, fontFamily: Zm.font),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.text,
      contentTextStyle: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, color: p.paper, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Zm.radius), side: BorderSide(color: p.border, width: 3)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Zm.radius), side: BorderSide(color: p.border, width: 3)),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.link, selectionHandleColor: p.link),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeUpwardsPageTransitionsBuilder()},
    ),
  );
}

/// The desk: off-white paper with a 40px dot grid (2px dots at 10% ink).
class ZmBackground extends StatelessWidget {
  const ZmBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Zm.paper,
        child: CustomPaint(painter: _DotPainter(Zm.dot), child: child),
      );
}

class _DotPainter extends CustomPainter {
  const _DotPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = 20.0; y < size.height; y += 40) {
      for (var x = 20.0; x < size.width; x += 40) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.color != color;
}

TextStyle get zmTitle => TextStyle(fontFamily: Zm.head, fontWeight: FontWeight.w700, fontSize: 22, color: Zm.text, height: 1.2);
TextStyle get zmSub => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 13, color: Zm.text2);
TextStyle get zmH2 => TextStyle(fontFamily: Zm.head, fontWeight: FontWeight.w700, fontSize: 18, color: Zm.text);
TextStyle get zmNote => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 13, color: Zm.text2, height: 1.4);
TextStyle get zmNoteInk => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 13, color: Zm.text2, height: 1.4);
TextStyle get zmLabel => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: Zm.text);
TextStyle get zmItemTitle => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 15, color: Zm.text);
TextStyle get zmItemSub => TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 13, color: Zm.text2, height: 1.35);
