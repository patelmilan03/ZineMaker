// Generated from shared/tokens/tokens.json and penpot.json by shared/tokens/build.mjs. Do not edit.
import 'package:flutter/painting.dart';

/// Colours that are the same in every theme (paper, spines, shadows).
abstract final class ZmFixed {
  /// Printed page on screen
  static const zinePaper = Color(0xFFFBFAF6);
  /// Stacked page edges
  static const zineStack = Color(0xFFF8F6F0);
  /// Lines between page edges
  static const zineStackLine = Color(0xFFD4CFC4);
  /// Mini-zine spine
  static const zineSpine = Color(0xFFF2EFE7);
  /// Spine when the cover has no colour
  static const zineSpineMute = Color(0xFF8E8AA6);
  /// Dims books beside the centre one
  static const zineDim = Color(0xFF4C4A63);
  /// Staple shade
  static const metalDark = Color(0xFFA9AAB3);
  /// Staple
  static const metalMid = Color(0xFFCFD0D6);
  /// Staple highlight
  static const metalLight = Color(0xFFF7F7F9);
  /// Soft shadows under physical objects
  static const shade = Color(0xFF1C1932);
  /// Signed-in dot
  static const online = Color(0xFF35C46A);
  /// Neutral ink on white paper: scrims and printed diagrams
  static const printInk = Color(0xFF23222B);
  /// Diagram secondary lines
  static const printInkSoft = Color(0xFF8A86A3);
  /// Cut lines
  static const cutLine = Color(0xFFC8553D);
}

abstract final class ZmSpace {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
  static const double xxxxl = 64;
}

abstract final class ZmRadius {
  static const double sm = 8;
  static const double md = 16;
  static const double pill = 9999;
}

abstract final class ZmBorder {
  static const double thin = 2;
  static const double ink = 3;
}

/// Offsets of the hard shadows. The colour is the theme's.
abstract final class ZmShadowOffset {
  static const sm = Offset(2, 2);
  static const md = Offset(4, 4);
  static const lg = Offset(6, 6);
  static const focus = Offset(4, 4);
}

/// Text styles without a colour.
abstract final class ZmType {
  static const bodyLg = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 18,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    height: 1.5556,
  );
  static const bodyMd = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 16,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.5,
  );
  static const bodySm = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
    height: 1.4286,
  );
  static const headlineLg = TextStyle(
    fontFamily: 'Rubik',
    fontSize: 36,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.36,
    height: 1.1667,
  );
  static const headlineMd = TextStyle(
    fontFamily: 'Rubik',
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: 0,
    height: 1.25,
  );
  static const headlineSm = TextStyle(
    fontFamily: 'Rubik',
    fontSize: 20,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
    height: 1.3,
  );
  static const headlineXl = TextStyle(
    fontFamily: 'Rubik',
    fontSize: 48,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.96,
    height: 1.0833,
  );
  static const labelLg = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 15,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.15,
    height: 1.3333,
  );
  static const labelMd = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 13,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.26,
    height: 1.2308,
  );
  static const labelSm = TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontSize: 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.44,
    height: 1.2727,
  );
}

class ZmPalette {
  const ZmPalette({
    required this.id,
    required this.name,
    this.dark = false,
    required this.paper,
    required this.dot,
    required this.surface,
    required this.surfaceRaised,
    required this.sunken,
    required this.subtle,
    required this.text,
    required this.text2,
    required this.border,
    required this.disabled,
    required this.action,
    required this.onAction,
    required this.action2,
    required this.onAction2,
    required this.accent,
    required this.accentSoft,
    required this.accentInk,
    required this.link,
    required this.warnText,
    required this.danger,
    required this.dangerBg,
    required this.onDanger,
    required this.shadow,
    required this.borderDisabled,
    required this.disabledBg,
  });

  final String id;
  final String name;
  final bool dark;
  final Color paper;
  final Color dot;
  final Color surface;
  final Color surfaceRaised;
  final Color sunken;
  final Color subtle;
  final Color text;
  final Color text2;
  final Color border;
  final Color disabled;
  final Color action;
  final Color onAction;
  final Color action2;
  final Color onAction2;
  final Color accent;
  final Color accentSoft;
  final Color accentInk;
  final Color link;
  final Color warnText;
  final Color danger;
  final Color dangerBg;
  final Color onDanger;
  final Color shadow;
  final Color borderDisabled;
  final Color disabledBg;

  /// Paper, primary, secondary, accent: the four dots on a picker tile.
  List<Color> get swatch => [paper, action, action2, accent];
}

const zmPalettes = <ZmPalette>[
  ZmPalette(
    id: 'lime',
    name: 'Loud lime',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1A1B1464),
    surface: Color(0xFFFCFBF7),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EEE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF1B1464),
    text2: Color(0xFF292572),
    border: Color(0xFF1B1464),
    disabled: Color(0xFF757962),
    action: Color(0xFFC8F031),
    onAction: Color(0xFF1B1464),
    action2: Color(0xFFFF4FA3),
    onAction2: Color(0xFF1B1464),
    accent: Color(0xFFFF8A3D),
    accentSoft: Color(0xFFFFDBC9),
    accentInk: Color(0xFF9A4600),
    link: Color(0xFFB7046C),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF1B1464),
    borderDisabled: Color(0xFF757962),
    disabledBg: Color(0xFFF3EEE4),
  ),
  ZmPalette(
    id: 'bubblegum',
    name: 'Bubblegum',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1A1B1464),
    surface: Color(0xFFFCFBF7),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EEE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF1B1464),
    text2: Color(0xFF292572),
    border: Color(0xFF1B1464),
    disabled: Color(0xFF757962),
    action: Color(0xFFFF4FA3),
    onAction: Color(0xFF1B1464),
    action2: Color(0xFFC8F031),
    onAction2: Color(0xFF1B1464),
    accent: Color(0xFFFF8A3D),
    accentSoft: Color(0xFFFFDBC9),
    accentInk: Color(0xFF9A4600),
    link: Color(0xFFB7046C),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF1B1464),
    borderDisabled: Color(0xFF757962),
    disabledBg: Color(0xFFF3EEE4),
  ),
  ZmPalette(
    id: 'tangerine',
    name: 'Tangerine',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1A1B1464),
    surface: Color(0xFFFCFBF7),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EEE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF1B1464),
    text2: Color(0xFF292572),
    border: Color(0xFF1B1464),
    disabled: Color(0xFF757962),
    action: Color(0xFFFF8A3D),
    onAction: Color(0xFF1B1464),
    action2: Color(0xFFFF4FA3),
    onAction2: Color(0xFF1B1464),
    accent: Color(0xFFC8F031),
    accentSoft: Color(0xFFEAF6A8),
    accentInk: Color(0xFF9A4600),
    link: Color(0xFFB7046C),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF1B1464),
    borderDisabled: Color(0xFF757962),
    disabledBg: Color(0xFFF3EEE4),
  ),
  ZmPalette(
    id: 'midnight',
    name: 'Midnight ink',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1A1B1464),
    surface: Color(0xFFFCFBF7),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EEE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF1B1464),
    text2: Color(0xFF292572),
    border: Color(0xFF1B1464),
    disabled: Color(0xFF757962),
    action: Color(0xFF292572),
    onAction: Color(0xFFF8F6F1),
    action2: Color(0xFFC8F031),
    onAction2: Color(0xFF1B1464),
    accent: Color(0xFFFF4FA3),
    accentSoft: Color(0xFFFFD9E4),
    accentInk: Color(0xFFB7046C),
    link: Color(0xFFB7046C),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF1B1464),
    borderDisabled: Color(0xFF757962),
    disabledBg: Color(0xFFF3EEE4),
  ),
  ZmPalette(
    id: 'dark',
    name: 'Dark',
    dark: true,
    paper: Color(0xFF121212),
    dot: Color(0x1AECECEC),
    surface: Color(0xFF1C1C1E),
    surfaceRaised: Color(0xFF2A2A2D),
    sunken: Color(0xFF121212),
    subtle: Color(0xFF3A3A3E),
    text: Color(0xFFECECEC),
    text2: Color(0xFFA8A8AD),
    border: Color(0xFF7C7C83),
    disabled: Color(0xFF8E8E93),
    action: Color(0xFFC8F031),
    onAction: Color(0xFF121212),
    action2: Color(0xFFFF77B8),
    onAction2: Color(0xFF121212),
    accent: Color(0xFF2A2A2D),
    accentSoft: Color(0xFF2A2A2D),
    accentInk: Color(0xFFFF77B8),
    link: Color(0xFFFF77B8),
    warnText: Color(0xFFFFCF70),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFF4A1C1C),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF000000),
    borderDisabled: Color(0xFF5E5E64),
    disabledBg: Color(0xFF1C1C1E),
  ),
  ZmPalette(
    id: 'minimal',
    name: 'Minimal',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1A1B1464),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFEFECE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF1B1464),
    text2: Color(0xFF474551),
    border: Color(0xFF1B1464),
    disabled: Color(0xFF8A8678),
    action: Color(0xFF1B1464),
    onAction: Color(0xFFF8F6F1),
    action2: Color(0xFFFFFFFF),
    onAction2: Color(0xFF1B1464),
    accent: Color(0xFFD81B7E),
    accentSoft: Color(0xFFEFECE4),
    accentInk: Color(0xFF1B1464),
    link: Color(0xFFD81B7E),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFFF8F6F1),
    borderDisabled: Color(0xFFBAB6A8),
    disabledBg: Color(0xFFEFECE4),
  ),
  ZmPalette(
    id: 'pastel',
    name: 'Pastel',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1F496580),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EEE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF496580),
    text2: Color(0xFF496580),
    border: Color(0xFF496580),
    disabled: Color(0xFF757962),
    action: Color(0xFFFFDBBB),
    onAction: Color(0xFF496580),
    action2: Color(0xFFBADDFF),
    onAction2: Color(0xFF2F4357),
    accent: Color(0xFFBAFFF5),
    accentSoft: Color(0xFFE6FFFB),
    accentInk: Color(0xFF2F4357),
    link: Color(0xFF496580),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF496580),
    borderDisabled: Color(0xFF757962),
    disabledBg: Color(0xFFF3EEE4),
  ),
  ZmPalette(
    id: 'cotton',
    name: 'Cotton candy skies',
    paper: Color(0xFFF8F6F1),
    dot: Color(0x1A1B1464),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EEE4),
    subtle: Color(0xFFE4DFD3),
    text: Color(0xFF1B1464),
    text2: Color(0xFF292572),
    border: Color(0xFF1B1464),
    disabled: Color(0xFF757962),
    action: Color(0xFFB298E7),
    onAction: Color(0xFF1B1464),
    action2: Color(0xFFF5B8D5),
    onAction2: Color(0xFF1B1464),
    accent: Color(0xFFB8E3E9),
    accentSoft: Color(0xFFF9BEDD),
    accentInk: Color(0xFF1B1464),
    link: Color(0xFFB7046C),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
    shadow: Color(0xFF1B1464),
    borderDisabled: Color(0xFF757962),
    disabledBg: Color(0xFFF3EEE4),
  ),
];
