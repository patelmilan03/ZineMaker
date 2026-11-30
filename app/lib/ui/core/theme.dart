// Look and feel from the demo's app.css: a lavender-to-slate desk, near-white
// ink on it, light paper surfaces for controls. Nunito for the UI, Courier
// Prime for the zine itself.

import 'package:flutter/material.dart';

abstract final class Zm {
  static const bgA = Color(0xFF85839F);
  static const bgB = Color(0xFF67657F);
  static const bgC = Color(0xFF4E4C64);
  static const onBg = Color(0xFFF6F5FA);
  static const onBg2 = Color(0xFFE8E6F1);
  static const glass = Color(0x21FFFFFF); // 13%
  static const glassLine = Color(0x38FFFFFF); // 22%
  static const surface = Color(0xFFF4F3F8);
  static const surface2 = Color(0xFFE9E7F0);
  static const surface3 = Color(0xFFDCD9E6);
  static const ink = Color(0xFF23222B);
  static const ink2 = Color(0xFF555368);
  static const line = Color(0xFFD2CFDD);
  static const warn = Color(0xFFF2B84B);
  static const warnInk = Color(0xFF3A2904);
  static const danger = Color(0xFFC4443C);
  static const cut = Color(0xFFC8553D);
  static const fab = Color(0xFFF1F0F6);
  static const accent = Color(0xFF4D47A8);
  static const near = Color(0xFF8A5A00);

  static const font = 'Nunito';
  static const printFont = 'Courier Prime';

  static const fabShadow = [
    BoxShadow(color: Color(0x521C1932), blurRadius: 16, offset: Offset(0, 6)),
    BoxShadow(color: Color(0x381C1932), blurRadius: 2, offset: Offset(0, 1)),
  ];

  static const motion = Duration(milliseconds: 220);
  static const ease = Cubic(0.3, 0.1, 0.2, 1);
}

ThemeData zmTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: Zm.font,
    colorScheme: ColorScheme.fromSeed(seedColor: Zm.bgB, primary: Zm.ink, surface: Zm.surface),
    scaffoldBackgroundColor: Zm.bgB,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Zm.onBg, displayColor: Zm.onBg, fontFamily: Zm.font),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Zm.ink,
      contentTextStyle: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, color: Colors.white, fontSize: 15),
      shape: StadiumBorder(),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Zm.accent, selectionHandleColor: Zm.accent),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeUpwardsPageTransitionsBuilder()},
    ),
  );
}

/// The desk: the demo's radial gradient behind every screen.
class ZmBackground extends StatelessWidget {
  const ZmBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.7, -1),
            radius: 1.4,
            colors: [Zm.bgA, Zm.bgB, Zm.bgC],
            stops: [0, 0.52, 1],
          ),
        ),
        child: child,
      );
}

const zmTitle = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 20, color: Zm.onBg, height: 1.2);
const zmSub = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w700, fontSize: 13, color: Zm.onBg2);
const zmH2 = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 18, color: Zm.onBg);
const zmNote = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 13, color: Zm.onBg2, height: 1.4);
const zmNoteInk = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 13, color: Zm.ink2, height: 1.4);
const zmLabel = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 14, color: Zm.ink);
const zmItemTitle = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w800, fontSize: 15, color: Zm.ink);
const zmItemSub = TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, fontSize: 13, color: Zm.ink2, height: 1.35);
