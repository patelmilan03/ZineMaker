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

/// The surface things lie on. Grid lines are its text colour, faint.
class ZmMat {
  const ZmMat({
    required this.mat,
    required this.matDeep,
    required this.onMat,
    required this.matPale,
    required this.edMat,
    required this.edDeep,
    required this.onEd,
    required this.edPale,
    required this.shadow,
    required this.action,
    required this.onAction,
    required this.actionFold,
  });

  final Color mat;
  final Color matDeep;
  final Color onMat;
  final Color matPale;
  final Color edMat;
  final Color edDeep;
  final Color onEd;
  final Color edPale;
  final Color shadow;
  final Color action;
  final Color onAction;
  final Color actionFold;
}

class ZmPalette {
  const ZmPalette({
    required this.id,
    required this.name,
    this.dark = false,
    required this.day,
    required this.night,
    required this.surface,
    required this.surfaceRaised,
    required this.sunken,
    required this.subtle,
    required this.text,
    required this.text2,
    required this.border,
    required this.optionBorder,
    required this.disabled,
    required this.disabledBg,
    required this.borderDisabled,
    required this.action2,
    required this.onAction2,
    required this.action2Soft,
    required this.accent,
    required this.accentSoft,
    required this.accentInk,
    required this.link,
    required this.select,
    required this.focusSheet,
    required this.solid,
    required this.onSolid,
    required this.solidFold,
    required this.warnText,
    required this.danger,
    required this.dangerBg,
    required this.onDanger,
  });

  final String id;
  final String name;
  final bool dark;
  final ZmMat day;
  final ZmMat night;
  final Color surface;
  final Color surfaceRaised;
  final Color sunken;
  final Color subtle;
  final Color text;
  final Color text2;
  final Color border;
  final Color optionBorder;
  final Color disabled;
  final Color disabledBg;
  final Color borderDisabled;
  final Color action2;
  final Color onAction2;
  final Color action2Soft;
  final Color accent;
  final Color accentSoft;
  final Color accentInk;
  final Color link;
  final Color select;
  final Color focusSheet;
  final Color solid;
  final Color onSolid;
  final Color solidFold;
  final Color warnText;
  final Color danger;
  final Color dangerBg;
  final Color onDanger;

  /// Mat, paper, primary, secondary: the colours on a picker tile.
  List<Color> get swatch => [day.mat, surface, day.action, action2];
}

const zmPalettes = <ZmPalette>[
  ZmPalette(
    id: 'mat',
    name: 'Cutting mat',
    day: ZmMat(
      mat: Color(0xFF0B4A3E),
      matDeep: Color(0xFF07372E),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFD9EFE5),
      edMat: Color(0xFF1F2C28),
      edDeep: Color(0xFF141E1B),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFD9EFE5),
      shadow: Color(0xFF021813),
      action: Color(0xFFFF96BB),
      onAction: Color(0xFF121614),
      actionFold: Color(0xFFA83263),
    ),
    night: ZmMat(
      mat: Color(0xFF10231E),
      matDeep: Color(0xFF0A1714),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFD9EFE5),
      edMat: Color(0xFF161B1A),
      edDeep: Color(0xFF0E1211),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFD9EFE5),
      shadow: Color(0xFF000000),
      action: Color(0xFFFF96BB),
      onAction: Color(0xFF121614),
      actionFold: Color(0xFFA83263),
    ),
    surface: Color(0xFFFBFCFA),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFEEF2EF),
    subtle: Color(0xFFCDD6D1),
    text: Color(0xFF121614),
    text2: Color(0xFF55625C),
    border: Color(0xFF121614),
    optionBorder: Color(0xFF7B8A83),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFF7E65A),
    onAction2: Color(0xFF121614),
    action2Soft: Color(0xFFFDF6B4),
    accent: Color(0xFFFF96BB),
    accentSoft: Color(0xFFFFE3ED),
    accentInk: Color(0xFFB3134F),
    link: Color(0xFFB3134F),
    select: Color(0xFFD61F69),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF121614),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFF6D7A74),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'lime',
    name: 'Loud lime',
    day: ZmMat(
      mat: Color(0xFFC8F031),
      matDeep: Color(0xFFA9CF17),
      onMat: Color(0xFF1B1464),
      matPale: Color(0xFF292572),
      edMat: Color(0xFF26253F),
      edDeep: Color(0xFF191832),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFDFE6C4),
      shadow: Color(0xFF3A4A00),
      action: Color(0xFFFF4FA3),
      onAction: Color(0xFF1B1464),
      actionFold: Color(0xFFA3125B),
    ),
    night: ZmMat(
      mat: Color(0xFF28330A),
      matDeep: Color(0xFF1A2206),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFE6F0C2),
      edMat: Color(0xFF1A1B18),
      edDeep: Color(0xFF111210),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFE6F0C2),
      shadow: Color(0xFF000000),
      action: Color(0xFFFF4FA3),
      onAction: Color(0xFF1B1464),
      actionFold: Color(0xFFA3125B),
    ),
    surface: Color(0xFFFDFDF8),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF1F3E6),
    subtle: Color(0xFFD6D9C6),
    text: Color(0xFF1B1464),
    text2: Color(0xFF4F4A86),
    border: Color(0xFF1B1464),
    optionBorder: Color(0xFF7F7BA6),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFFFFFFF),
    onAction2: Color(0xFF1B1464),
    action2Soft: Color(0xFFE9F7B0),
    accent: Color(0xFFFF8A3D),
    accentSoft: Color(0xFFFFE0EF),
    accentInk: Color(0xFFB7046C),
    link: Color(0xFFB7046C),
    select: Color(0xFFD61F69),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF1B1464),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFF7A76A8),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'bubblegum',
    name: 'Bubblegum',
    day: ZmMat(
      mat: Color(0xFFFF9CCB),
      matDeep: Color(0xFFEF7DB5),
      onMat: Color(0xFF3A0A2A),
      matPale: Color(0xFF4D1238),
      edMat: Color(0xFF36212D),
      edDeep: Color(0xFF24141D),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFF7DBE9),
      shadow: Color(0xFF5C0F38),
      action: Color(0xFFC8F031),
      onAction: Color(0xFF3A0A2A),
      actionFold: Color(0xFF6B8504),
    ),
    night: ZmMat(
      mat: Color(0xFF3D1229),
      matDeep: Color(0xFF290B1B),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFF7DBE9),
      edMat: Color(0xFF1F171B),
      edDeep: Color(0xFF140E11),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFF7DBE9),
      shadow: Color(0xFF000000),
      action: Color(0xFFC8F031),
      onAction: Color(0xFF3A0A2A),
      actionFold: Color(0xFF6B8504),
    ),
    surface: Color(0xFFFFFAFD),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFFBEFF5),
    subtle: Color(0xFFECD3E0),
    text: Color(0xFF3A0A2A),
    text2: Color(0xFF7A4C67),
    border: Color(0xFF3A0A2A),
    optionBorder: Color(0xFFA5788F),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFFFFFFF),
    onAction2: Color(0xFF3A0A2A),
    action2Soft: Color(0xFFFFE0EF),
    accent: Color(0xFFFF4FA3),
    accentSoft: Color(0xFFF0FBC6),
    accentInk: Color(0xFFA3125B),
    link: Color(0xFFA3125B),
    select: Color(0xFFD61F69),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF3A0A2A),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFFA5788F),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'tangerine',
    name: 'Tangerine',
    day: ZmMat(
      mat: Color(0xFFFF8A3D),
      matDeep: Color(0xFFEC7223),
      onMat: Color(0xFF2E1200),
      matPale: Color(0xFF3F1A02),
      edMat: Color(0xFF33251B),
      edDeep: Color(0xFF211710),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFFAE2D0),
      shadow: Color(0xFF5C2200),
      action: Color(0xFFFFF0A8),
      onAction: Color(0xFF2E1200),
      actionFold: Color(0xFFB08400),
    ),
    night: ZmMat(
      mat: Color(0xFF3A1D08),
      matDeep: Color(0xFF271304),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFFAE2D0),
      edMat: Color(0xFF1E1915),
      edDeep: Color(0xFF13100D),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFFAE2D0),
      shadow: Color(0xFF000000),
      action: Color(0xFFFFF0A8),
      onAction: Color(0xFF2E1200),
      actionFold: Color(0xFFB08400),
    ),
    surface: Color(0xFFFFFCF9),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFFAF1EA),
    subtle: Color(0xFFECD9CB),
    text: Color(0xFF2E1200),
    text2: Color(0xFF75543F),
    border: Color(0xFF2E1200),
    optionBorder: Color(0xFFA07D67),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFC8F031),
    onAction2: Color(0xFF2E1200),
    action2Soft: Color(0xFFEAF6A8),
    accent: Color(0xFFFF4FA3),
    accentSoft: Color(0xFFFFE6D3),
    accentInk: Color(0xFF9A4600),
    link: Color(0xFF9A4600),
    select: Color(0xFFC2410C),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF2E1200),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFFA07D67),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'midnight',
    name: 'Midnight ink',
    day: ZmMat(
      mat: Color(0xFF292572),
      matDeep: Color(0xFF1B1464),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFDCDAF7),
      edMat: Color(0xFF1D1B38),
      edDeep: Color(0xFF131127),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFDCDAF7),
      shadow: Color(0xFF07042B),
      action: Color(0xFFC8F031),
      onAction: Color(0xFF1B1464),
      actionFold: Color(0xFF6B8504),
    ),
    night: ZmMat(
      mat: Color(0xFF141235),
      matDeep: Color(0xFF0C0A24),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFDCDAF7),
      edMat: Color(0xFF15151D),
      edDeep: Color(0xFF0D0D13),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFDCDAF7),
      shadow: Color(0xFF000000),
      action: Color(0xFFC8F031),
      onAction: Color(0xFF1B1464),
      actionFold: Color(0xFF6B8504),
    ),
    surface: Color(0xFFFBFBFE),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF0F0F7),
    subtle: Color(0xFFD5D4E6),
    text: Color(0xFF1B1464),
    text2: Color(0xFF54507F),
    border: Color(0xFF1B1464),
    optionBorder: Color(0xFF827FA8),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFFF9CCB),
    onAction2: Color(0xFF1B1464),
    action2Soft: Color(0xFFFFD9E4),
    accent: Color(0xFFFF4FA3),
    accentSoft: Color(0xFFEEF9C4),
    accentInk: Color(0xFFB7046C),
    link: Color(0xFFB7046C),
    select: Color(0xFFD61F69),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF1B1464),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFF827FA8),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'dark',
    name: 'Dark',
    dark: true,
    day: ZmMat(
      mat: Color(0xFF1C1C1E),
      matDeep: Color(0xFF121212),
      onMat: Color(0xFFECECEC),
      matPale: Color(0xFFBDBDC2),
      edMat: Color(0xFF1A1A1C),
      edDeep: Color(0xFF101011),
      onEd: Color(0xFFECECEC),
      edPale: Color(0xFFBDBDC2),
      shadow: Color(0xFF000000),
      action: Color(0xFFFF77B8),
      onAction: Color(0xFF121212),
      actionFold: Color(0xFF8F2A5C),
    ),
    night: ZmMat(
      mat: Color(0xFF1C1C1E),
      matDeep: Color(0xFF121212),
      onMat: Color(0xFFECECEC),
      matPale: Color(0xFFBDBDC2),
      edMat: Color(0xFF1A1A1C),
      edDeep: Color(0xFF101011),
      onEd: Color(0xFFECECEC),
      edPale: Color(0xFFBDBDC2),
      shadow: Color(0xFF000000),
      action: Color(0xFFFF77B8),
      onAction: Color(0xFF121212),
      actionFold: Color(0xFF8F2A5C),
    ),
    surface: Color(0xFF262629),
    surfaceRaised: Color(0xFF313135),
    sunken: Color(0xFF1C1C1E),
    subtle: Color(0xFF3F3F44),
    text: Color(0xFFECECEC),
    text2: Color(0xFFB4B4BA),
    border: Color(0xFFA5A5AB),
    optionBorder: Color(0xFF83838B),
    disabled: Color(0xFF9B9BA1),
    disabledBg: Color(0xFF262629),
    borderDisabled: Color(0xFF5E5E64),
    action2: Color(0xFFC8F031),
    onAction2: Color(0xFF121212),
    action2Soft: Color(0xFFE6F79A),
    accent: Color(0xFFFF77B8),
    accentSoft: Color(0xFF4A2438),
    accentInk: Color(0xFFFF93C7),
    link: Color(0xFFFF93C7),
    select: Color(0xFFD61F69),
    focusSheet: Color(0xFFC8F031),
    solid: Color(0xFFECECEC),
    onSolid: Color(0xFF121212),
    solidFold: Color(0xFF83838B),
    warnText: Color(0xFFFFCF70),
    danger: Color(0xFFFF8F86),
    dangerBg: Color(0xFF4A1C1C),
    onDanger: Color(0xFF121212),
  ),
  ZmPalette(
    id: 'minimal',
    name: 'Minimal',
    day: ZmMat(
      mat: Color(0xFFECEAE4),
      matDeep: Color(0xFFDEDBD3),
      onMat: Color(0xFF1F1E24),
      matPale: Color(0xFF4E4C55),
      edMat: Color(0xFFDEDCD6),
      edDeep: Color(0xFFF3F2EE),
      onEd: Color(0xFF1F1E24),
      edPale: Color(0xFF4E4C55),
      shadow: Color(0xFF4E4A3F),
      action: Color(0xFF1F1E24),
      onAction: Color(0xFFFFFFFF),
      actionFold: Color(0xFF8A8790),
    ),
    night: ZmMat(
      mat: Color(0xFF232327),
      matDeep: Color(0xFF19191C),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFCFCDD4),
      edMat: Color(0xFF1C1C1F),
      edDeep: Color(0xFF131315),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFCFCDD4),
      shadow: Color(0xFF000000),
      action: Color(0xFFFFFFFF),
      onAction: Color(0xFF1F1E24),
      actionFold: Color(0xFF8A8790),
    ),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3F2EE),
    subtle: Color(0xFFDCD9D1),
    text: Color(0xFF1F1E24),
    text2: Color(0xFF5B5963),
    border: Color(0xFF1F1E24),
    optionBorder: Color(0xFF8A8790),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFFFFFFF),
    onAction2: Color(0xFF1F1E24),
    action2Soft: Color(0xFFEFECE4),
    accent: Color(0xFFD81B7E),
    accentSoft: Color(0xFFF3F0E8),
    accentInk: Color(0xFFB0125F),
    link: Color(0xFFB0125F),
    select: Color(0xFFD81B7E),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF1F1E24),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFF8A8790),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'pastel',
    name: 'Pastel',
    day: ZmMat(
      mat: Color(0xFFBADAF2),
      matDeep: Color(0xFFA3C9E6),
      onMat: Color(0xFF24384C),
      matPale: Color(0xFF34495E),
      edMat: Color(0xFFDCEBF5),
      edDeep: Color(0xFFEFF6FB),
      onEd: Color(0xFF24384C),
      edPale: Color(0xFF34495E),
      shadow: Color(0xFF2F4D66),
      action: Color(0xFFFFDBBB),
      onAction: Color(0xFF24384C),
      actionFold: Color(0xFFC4834A),
    ),
    night: ZmMat(
      mat: Color(0xFF1D2D3B),
      matDeep: Color(0xFF142029),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFD5E6F2),
      edMat: Color(0xFF181D22),
      edDeep: Color(0xFF0F1316),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFD5E6F2),
      shadow: Color(0xFF000000),
      action: Color(0xFFFFDBBB),
      onAction: Color(0xFF24384C),
      actionFold: Color(0xFFC4834A),
    ),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF1F6FA),
    subtle: Color(0xFFD5E2EC),
    text: Color(0xFF24384C),
    text2: Color(0xFF4A6076),
    border: Color(0xFF24384C),
    optionBorder: Color(0xFF7B91A6),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFBAFFF5),
    onAction2: Color(0xFF24384C),
    action2Soft: Color(0xFFE6FFFB),
    accent: Color(0xFFFFC39A),
    accentSoft: Color(0xFFFFF0E2),
    accentInk: Color(0xFF8A4A16),
    link: Color(0xFF8A4A16),
    select: Color(0xFFC2560C),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF24384C),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFF7B91A6),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
  ZmPalette(
    id: 'cotton',
    name: 'Cotton candy skies',
    day: ZmMat(
      mat: Color(0xFFBDA6EC),
      matDeep: Color(0xFFA68BDF),
      onMat: Color(0xFF1B1464),
      matPale: Color(0xFF272069),
      edMat: Color(0xFF2D2740),
      edDeep: Color(0xFF1E192D),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFE8DFF8),
      shadow: Color(0xFF2C1A63),
      action: Color(0xFFFFD0E4),
      onAction: Color(0xFF1B1464),
      actionFold: Color(0xFFB85486),
    ),
    night: ZmMat(
      mat: Color(0xFF28203F),
      matDeep: Color(0xFF1B152C),
      onMat: Color(0xFFFFFFFF),
      matPale: Color(0xFFE8DFF8),
      edMat: Color(0xFF1A181F),
      edDeep: Color(0xFF111015),
      onEd: Color(0xFFFFFFFF),
      edPale: Color(0xFFE8DFF8),
      shadow: Color(0xFF000000),
      action: Color(0xFFFFD0E4),
      onAction: Color(0xFF1B1464),
      actionFold: Color(0xFFB85486),
    ),
    surface: Color(0xFFFEFCFF),
    surfaceRaised: Color(0xFFFFFFFF),
    sunken: Color(0xFFF6F2FC),
    subtle: Color(0xFFE0D7F0),
    text: Color(0xFF1B1464),
    text2: Color(0xFF544F82),
    border: Color(0xFF1B1464),
    optionBorder: Color(0xFF8A80AE),
    disabled: Color(0xFF5B6762),
    disabledBg: Color(0xFFEEF2EF),
    borderDisabled: Color(0xFF93A19A),
    action2: Color(0xFFB8E9EF),
    onAction2: Color(0xFF1B1464),
    action2Soft: Color(0xFFE2F7FA),
    accent: Color(0xFFF5B8D5),
    accentSoft: Color(0xFFFDEAF4),
    accentInk: Color(0xFF8F2563),
    link: Color(0xFF8F2563),
    select: Color(0xFFB8307F),
    focusSheet: Color(0xFF1F4FB8),
    solid: Color(0xFF1B1464),
    onSolid: Color(0xFFFFFFFF),
    solidFold: Color(0xFF8A80AE),
    warnText: Color(0xFF7A5200),
    danger: Color(0xFFBA1A1A),
    dangerBg: Color(0xFFFFDAD6),
    onDanger: Color(0xFFFFFFFF),
  ),
];
