// The eight colour themes (Penpot 01 Foundations > Theme palettes, web
// src/app/theme.ts). A palette fills the same named slots on every screen:
// paper, panels, text, the two action colours and the accent. The ink
// outline and hard shadows are part of the look, not of a theme, except in the
// themes that change them on purpose (minimal, pastel, dark).

import 'package:flutter/painting.dart';

class ZmPalette {
  const ZmPalette({
    required this.id,
    required this.name,
    this.paper = const Color(0xFFF8F6F1),
    this.dot = const Color(0x1A1B1464), // 10% ink
    this.surface = const Color(0xFFFCFBF7),
    this.surfaceRaised = const Color(0xFFFFFFFF),
    this.sunken = const Color(0xFFF3EEE4),
    this.subtle = const Color(0xFFE4DFD3),
    this.text = const Color(0xFF1B1464),
    this.text2 = const Color(0xFF292572),
    this.border = const Color(0xFF1B1464),
    this.disabled = const Color(0xFF757962),
    this.shadow = const Color(0xFF1B1464),
    this.action = const Color(0xFFC8F031),
    this.onAction = const Color(0xFF1B1464),
    this.action2 = const Color(0xFFFF4FA3),
    this.onAction2 = const Color(0xFF1B1464),
    this.accent = const Color(0xFFFF8A3D),
    this.accentSoft = const Color(0xFFFFDBC9),
    this.accentInk = const Color(0xFF9A4600),
    this.link = const Color(0xFFB7046C),
    this.dark = false,
  });

  final String id;
  final String name;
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
  final Color shadow;
  final Color action;
  final Color onAction;
  final Color action2;
  final Color onAction2;
  final Color accent;
  final Color accentSoft;
  final Color accentInk;
  final Color link;
  final bool dark;

  /// Paper, primary, secondary, accent: the four dots on a picker tile.
  List<Color> get swatch => [paper, action, action2, accent];
}

const _lime = ZmPalette(id: 'lime', name: 'Loud lime');

const _bubblegum = ZmPalette(
  id: 'bubblegum',
  name: 'Bubblegum',
  action: Color(0xFFFF4FA3),
  action2: Color(0xFFC8F031),
  accent: Color(0xFFFF8A3D),
);

const _tangerine = ZmPalette(
  id: 'tangerine',
  name: 'Tangerine',
  action: Color(0xFFFF8A3D),
  action2: Color(0xFFFF4FA3),
  accent: Color(0xFFC8F031),
  accentSoft: Color(0xFFEAF6A8),
);

const _midnight = ZmPalette(
  id: 'midnight',
  name: 'Midnight ink',
  action: Color(0xFF292572),
  onAction: Color(0xFFF8F6F1),
  action2: Color(0xFFC8F031),
  accent: Color(0xFFFF4FA3),
  accentSoft: Color(0xFFFFD9E4),
  accentInk: Color(0xFFB7046C),
);

const _dark = ZmPalette(
  id: 'dark',
  name: 'Dark',
  paper: Color(0xFF13111C),
  dot: Color(0x1AEDE9FE),
  surface: Color(0xFF1D1A2B),
  surfaceRaised: Color(0xFF2A2640),
  sunken: Color(0xFF13111C),
  subtle: Color(0xFF2A2640),
  text: Color(0xFFEDE9FE),
  text2: Color(0xFFAFABBF),
  border: Color(0xFF8B8898),
  disabled: Color(0xFF9693A4),
  shadow: Color(0xFF0B0A12),
  action: Color(0xFFA78BFA),
  onAction: Color(0xFF13111C),
  action2: Color(0xFFF9A8D4),
  onAction2: Color(0xFF13111C),
  accent: Color(0xFF2A2640),
  accentSoft: Color(0xFF2A2640),
  accentInk: Color(0xFFF9A8D4),
  link: Color(0xFFF9A8D4),
  dark: true,
);

const _minimal = ZmPalette(
  id: 'minimal',
  name: 'Minimal',
  surface: Color(0xFFFFFFFF),
  sunken: Color(0xFFEFECE4),
  disabled: Color(0xFF8A8678),
  text2: Color(0xFF474551),
  shadow: Color(0xFFF8F6F1),
  action: Color(0xFF1B1464),
  onAction: Color(0xFFF8F6F1),
  action2: Color(0xFFFFFFFF),
  accent: Color(0xFFD81B7E),
  accentSoft: Color(0xFFEFECE4),
  accentInk: Color(0xFF1B1464),
  link: Color(0xFFD81B7E),
);

const _pastel = ZmPalette(
  id: 'pastel',
  name: 'Pastel',
  dot: Color(0x1F496580),
  surface: Color(0xFFFFFFFF),
  text: Color(0xFF496580),
  text2: Color(0xFF496580),
  border: Color(0xFF496580),
  shadow: Color(0xFF496580),
  action: Color(0xFFFFDBBB),
  onAction: Color(0xFF496580),
  action2: Color(0xFFBADDFF),
  onAction2: Color(0xFF2F4357),
  accent: Color(0xFFBAFFF5),
  accentSoft: Color(0xFFE6FFFB),
  accentInk: Color(0xFF2F4357),
  link: Color(0xFF496580),
);

const _cotton = ZmPalette(
  id: 'cotton',
  name: 'Cotton candy skies',
  surface: Color(0xFFFFFFFF),
  action: Color(0xFFB298E7),
  action2: Color(0xFFF5B8D5),
  accent: Color(0xFFB8E3E9),
  accentSoft: Color(0xFFF9BEDD),
  accentInk: Color(0xFF1B1464),
);

const zmPalettes = <ZmPalette>[_lime, _bubblegum, _tangerine, _midnight, _dark, _minimal, _pastel, _cotton];

ZmPalette zmPaletteById(String? id) => zmPalettes.firstWhere((p) => p.id == id, orElse: () => _lime);
