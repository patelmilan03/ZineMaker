// The cutting mat look (DESIGN.md "The cutting mat", Penpot page 16): tools and
// pages lie on a gridded mat, flat square sheets of paper hold the controls.
// Colours come from the current palette (palette.dart), day or night, so every
// screen follows the look the person picked.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'palette.dart';

export 'palette.dart' show ZmFixed, ZmMat, ZmPalette;

abstract final class Zm {
  /// The palette in use. Change it with [use]; never assign directly.
  static ZmPalette palette = zmPalettes.first;
  static bool night = false;

  /// Notifies when the colours change (the app root rebuilds on it).
  static final ValueNotifier<(ZmPalette, bool)> listenable = ValueNotifier((palette, night));

  static void use(ZmPalette p, {bool? night}) {
    palette = p;
    Zm.night = night ?? Zm.night;
    listenable.value = (p, Zm.night);
  }

  // On the mat.
  static ZmMat get _m => night ? palette.night : palette.day;
  static Color get mat => _m.mat;
  static Color get matDeep => _m.matDeep;
  static Color get onMat => _m.onMat;
  static Color get matPale => _m.matPale;
  static Color get edMat => _m.edMat;
  static Color get edDeep => _m.edDeep;
  static Color get onEd => _m.onEd;
  static Color get edPale => _m.edPale;
  static Color get shadow => _m.shadow;

  // On paper.
  static Color get panel => palette.surface;
  static Color get raised => palette.surfaceRaised;
  static Color get sunken => palette.sunken;
  static Color get subtle => palette.subtle;
  static Color get text => palette.text;
  static Color get text2 => palette.text2;
  static Color get border => palette.border;
  static Color get optionBorder => palette.optionBorder;
  static Color get disabled => palette.disabled;
  static Color get disabledBg => palette.disabledBg;
  static Color get action => palette.action;
  static Color get onAction => palette.onAction;
  static Color get actionFold => palette.actionFold;
  static Color get lemon => palette.action2;
  static Color get onLemon => palette.onAction2;
  static Color get lemonSoft => palette.action2Soft;
  static Color get accentSoft => palette.accentSoft;
  static Color get accentInk => palette.accentInk;
  static Color get select => palette.select;
  static Color get focusSheet => palette.focusSheet;
  static Color get solid => palette.solid;
  static Color get onSolid => palette.onSolid;
  static Color get solidFold => palette.solidFold;
  static Color get warnText => palette.warnText;
  static Color get danger => palette.danger;
  static Color get onDanger => palette.onDanger;
  static Color get link => palette.link;

  // Names from the first look, mapped onto the slots above.
  static Color get onBg => _m.onMat;
  static Color get onBg2 => _m.matPale;
  static Color get surface => palette.surface;
  static Color get surface2 => palette.sunken;
  static Color get surface3 => palette.subtle;
  static Color get ink => palette.text;
  static Color get ink2 => palette.text2;
  static Color get line => palette.subtle;
  static Color get warn => palette.action2;
  static Color get warnInk => palette.onAction2;
  static Color get accent => palette.link;
  static Color get near => palette.warnText;
  static Color get cut => palette.select;

  static const font = 'AnekLatin';
  static const head = 'AnekLatin';
  static const printFont = 'Courier Prime';

  /// Outline of options and fields on paper.
  static const borderWidth = 1.5;

  /// Paper lies on the mat with one soft shadow.
  static List<BoxShadow> get paperShadow => [BoxShadow(color: shadow.withValues(alpha: 0.4), blurRadius: 30, offset: const Offset(0, 14))];

  /// A folded zine: a few sheets thick, then the soft shadow.
  static List<BoxShadow> get stackShadow => [
        BoxShadow(color: shadow.withValues(alpha: 0.45), blurRadius: 30, offset: const Offset(14, 20)),
        const BoxShadow(color: ZmFixed.zineStack, offset: Offset(5, 5)),
        const BoxShadow(color: ZmFixed.zineStackLine, offset: Offset(4, 4)),
        const BoxShadow(color: ZmFixed.zineStack, offset: Offset(2, 2)),
      ];

  static const motion = Duration(milliseconds: 260);
  static const ease = Cubic(0.2, 0.9, 0.25, 1);
}

ThemeData zmTheme() {
  final p = Zm.palette;
  final brightness = p.dark ? Brightness.dark : Brightness.light;
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: Zm.font,
    colorScheme: ColorScheme.fromSeed(
      seedColor: p.action,
      brightness: brightness,
      primary: p.solid,
      onPrimary: p.onSolid,
      surface: p.surface,
    ),
    scaffoldBackgroundColor: Zm.mat,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: p.text, displayColor: p.text, fontFamily: Zm.font),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.solid,
      contentTextStyle: TextStyle(fontFamily: Zm.font, fontWeight: FontWeight.w600, color: p.onSolid, fontSize: 16),
      actionTextColor: p.dark ? p.link : p.action,
      shape: const RoundedRectangleBorder(),
    ),
    dialogTheme: DialogThemeData(backgroundColor: p.surface, shape: const RoundedRectangleBorder()),
    textSelectionTheme: TextSelectionThemeData(cursorColor: p.link, selectionHandleColor: p.link, selectionColor: p.accentSoft),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// The mat: a grid every 40 px with a stronger line every 200 px. The editor
/// lies on its own, quieter mat so the pages stand out.
class ZmBackground extends StatelessWidget {
  const ZmBackground({super.key, required this.child, this.editor = false});

  final Widget child;
  final bool editor;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: zmBars(editor ? Zm.onEd : Zm.onMat),
        child: ColoredBox(
          color: editor ? Zm.edMat : Zm.mat,
          child: CustomPaint(
            painter: MatPainter(editor ? Zm.onEd : Zm.onMat, strength: editor ? 0.055 : 0.09),
            child: child,
          ),
        ),
      );
}

/// The phone's status icons, as light or dark as the [text] at the top.
SystemUiOverlayStyle zmBars(Color text) => SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: text.computeLuminance() > 0.5 ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarContrastEnforced: false,
    );

class MatPainter extends CustomPainter {
  const MatPainter(this.line, {this.strength = 0.09, this.step = 40});

  final Color line;
  final double strength;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final minor = Paint()..color = line.withValues(alpha: strength);
    final major = Paint()..color = line.withValues(alpha: strength * 2);
    for (var i = 0; i * step < size.width; i++) {
      canvas.drawRect(Rect.fromLTWH(i * step, 0, 1, size.height), i % 5 == 0 ? major : minor);
    }
    for (var i = 0; i * step < size.height; i++) {
      canvas.drawRect(Rect.fromLTWH(0, i * step, size.width, 1), i % 5 == 0 ? major : minor);
    }
  }

  @override
  bool shouldRepaint(MatPainter old) => old.line != line || old.strength != strength || old.step != step;
}

/// A sheet with its top right corner folded over.
class FoldedCorner extends CustomPainter {
  const FoldedCorner({required this.color, required this.fold, this.size = 15});

  final Color color;
  final Color fold;
  final double size;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawPath(
      Path()
        ..lineTo(s.width - size, 0)
        ..lineTo(s.width, size)
        ..lineTo(s.width, s.height)
        ..lineTo(0, s.height)
        ..close(),
      Paint()..color = color,
    );
    canvas.drawPath(
      Path()
        ..moveTo(s.width - size, 0)
        ..lineTo(s.width, size)
        ..lineTo(s.width - size, size)
        ..close(),
      Paint()..color = fold,
    );
  }

  @override
  bool shouldRepaint(FoldedCorner old) => old.color != color || old.fold != fold || old.size != size;
}

TextStyle _t(double size, FontWeight weight, Color color, [double height = 1.3]) =>
    TextStyle(fontFamily: Zm.font, fontWeight: weight, fontSize: size, color: color, height: height, leadingDistribution: TextLeadingDistribution.even);

// On the mat.
TextStyle get zmTitle => _t(20, FontWeight.w700, Zm.onMat, 1.15);
TextStyle get zmSub => _t(15, FontWeight.w500, Zm.matPale);
TextStyle get zmBig => _t(38, FontWeight.w800, Zm.onMat, 1).copyWith(letterSpacing: -0.76);
TextStyle get zmNote => _t(16, FontWeight.w500, Zm.matPale, 1.4);

// On paper.
TextStyle get zmH1 => _t(26, FontWeight.w800, Zm.text, 1.05).copyWith(letterSpacing: -0.26);
TextStyle get zmH2 => _t(22, FontWeight.w800, Zm.text, 1.1).copyWith(letterSpacing: -0.22);
TextStyle get zmBody => _t(17, FontWeight.w500, Zm.text, 1.4);
TextStyle get zmNoteInk => _t(15, FontWeight.w500, Zm.text2, 1.35);
TextStyle get zmLabel => _t(15, FontWeight.w700, Zm.text, 1.2);
TextStyle get zmItemTitle => _t(17, FontWeight.w600, Zm.text, 1.2);
TextStyle get zmItemSub => _t(15, FontWeight.w500, Zm.text2, 1.3);
