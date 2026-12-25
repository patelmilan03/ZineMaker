// Stickers, tape, stamps, letters and finger drawing on a page (#230). They
// lie on top of everything else on the page: stickers first, then the drawing.
// Same JSON as web/src/core/decor.ts, which draws them but can't make them.

import 'dart:math' as math;

import 'config.dart';
import 'items.dart' show Frac;

/// Boxes are fractions of the page, like added items; [rotation] is any number of degrees.
class Sticker {
  const Sticker({required this.id, required this.kind, required this.x, required this.y, required this.w, required this.h, this.rotation = 0, this.color});

  factory Sticker.fromJson(Map<String, dynamic> json) => Sticker(
        id: json['id'] as String,
        kind: json['kind'] as String,
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        w: (json['w'] as num).toDouble(),
        h: (json['h'] as num).toDouble(),
        rotation: (json['rotation'] as num).toDouble(),
        color: json['color'] as String?,
      );

  final String id;
  final String kind; // one of stickerKinds; an unknown one is kept but not drawn
  final double x, y, w, h;
  final double rotation;
  final String? color; // #rrggbb; null = the sticker's own colour

  Frac get frac => (x: x, y: y, w: w, h: h);

  Sticker copyWith({String? id, Frac? frac, double? rotation, String? color}) => Sticker(
        id: id ?? this.id,
        kind: kind,
        x: frac?.x ?? x,
        y: frac?.y ?? y,
        w: frac?.w ?? w,
        h: frac?.h ?? h,
        rotation: rotation ?? this.rotation,
        color: color ?? this.color,
      );

  Map<String, Object?> toJson() =>
      {'id': id, 'kind': kind, 'x': x, 'y': y, 'w': w, 'h': h, 'rotation': rotation, if (color != null) 'color': color};
}

enum StrokeTool {
  pen('Pen', width: 1, alpha: 1),
  marker('Marker', width: 2.6, alpha: 0.45),
  pencil('Pencil', width: 0.7, alpha: 0.72);

  const StrokeTool(this.label, {required this.width, required this.alpha});
  final String label;

  /// Line width against the chosen one, and how much of the ink shows.
  final double width, alpha;

  static StrokeTool parse(String key) => values.firstWhere((v) => v.name == key, orElse: () => pen);
}

class Stroke {
  const Stroke({required this.tool, required this.color, required this.width, required this.points});

  factory Stroke.fromJson(Map<String, dynamic> json) => Stroke(
        tool: StrokeTool.parse(json['tool'] as String),
        color: json['color'] as String,
        width: (json['width'] as num).toDouble(),
        points: [for (final v in json['points'] as List) (v as num).toDouble()],
      );

  final StrokeTool tool;
  final String color;
  final double width; // fraction of the page width
  final List<double> points; // x, y, x, y… as fractions of the page

  Map<String, Object?> toJson() => {'tool': tool.name, 'color': color, 'width': width, 'points': points};
}

/// Tape: its colour and its stripes.
const tapes = <String, (String, String)>{
  'tape-pink': ('#ff96bb', '#ffc4d8'),
  'tape-lemon': ('#f7e65a', '#fdf6b4'),
  'tape-sky': ('#a6d8f5', '#d5edfa'),
  'tape-green': ('#0b4a3e', '#2c6a5d'),
  'tape-ink': ('#141614', '#3c4843'),
  'tape-orange': ('#ffb35c', '#ffd7a6'),
};

enum StickerGroup {
  tape('Tape'),
  stamps('Stamps'),
  shapes('Shapes'),
  letters('Letters');

  const StickerGroup(this.label);
  final String label;
}

final stickerKinds = <StickerGroup, List<String>>{
  StickerGroup.tape: tapes.keys.toList(),
  StickerGroup.stamps: const ['star', 'smile', 'wow', 'heart', 'new', 'postmark'],
  StickerGroup.shapes: const ['circle', 'square', 'triangle', 'arrow', 'line', 'frame'],
  StickerGroup.letters: [for (final c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&!?'.split('')) 'letter-$c'],
};

/// What a sticker is called when read out.
String stickerName(String kind) {
  if (kind.startsWith('letter-')) return kind.substring(7);
  if (kind.startsWith('tape-')) return '${kind.substring(5)} tape';
  return kind == 'new' ? 'new stamp' : kind;
}

/// Colours a sticker can be given, and the pens' inks.
const stickerColors = ['#ff96bb', '#f7e65a', '#a6d8f5', '#0b4a3e', '#b3134f', '#141614', '#ffffff'];
const penColors = ['#141614', '#b3134f', '#1f4fb8', '#0b4a3e', '#ff96bb', '#f7e65a'];

/// The names of both, for screen readers.
const decorColorNames = {
  '#ff96bb': 'Pink',
  '#f7e65a': 'Lemon',
  '#a6d8f5': 'Sky',
  '#0b4a3e': 'Green',
  '#b3134f': 'Berry',
  '#141614': 'Black',
  '#ffffff': 'White',
  '#1f4fb8': 'Blue',
};

const stickerInk = '#141614';

/// Backgrounds that need white words.
const _dark = {'#141614', '#0b4a3e', '#b3134f', '#1f4fb8'};
String onStickerColor(String bg) => _dark.contains(bg) ? '#ffffff' : stickerInk;

/// Height of a capital letter in em, to centre words on a sticker the same way everywhere.
const capEm = {
  FontId.mono: 0.58,
  FontId.sans: 0.7275,
  FontId.serif: 0.7,
  FontId.hand: 0.72,
  FontId.display: 0.708,
  FontId.condensed: 0.81,
};

const _letterColors = ['#f7e65a', '#ff96bb', '#141614', '#ffffff', '#a6d8f5'];
const _letterFonts = [FontId.display, FontId.condensed, FontId.serif, FontId.mono, FontId.sans];

/// The words, font and colour of a sticker with words on a block of colour; null for the others.
({String text, FontId font, String color})? stickerWords(String kind) {
  if (kind == 'wow') return (text: 'WOW', font: FontId.condensed, color: '#f7e65a');
  if (kind == 'new') return (text: 'NEW!', font: FontId.condensed, color: '#ff96bb');
  if (!kind.startsWith('letter-') || kind.length != 8) return null;
  final n = kind.codeUnitAt(7) % 5;
  return (text: kind[7], font: _letterFonts[n], color: _letterColors[n]);
}

// ---------------------------------------------------------------- making them

/// Sticker widths, as fractions of the page.
const stickerMinW = 0.06, stickerMaxW = 1.4;

/// A new sticker of [kind], the [count]th on its page: each lands a little
/// away from the one before. [aspect] is the page's width over its height.
Sticker newSticker(String kind, String id, int count, double aspect) {
  final tape = kind.startsWith('tape-');
  final flat = kind == 'line' || kind == 'arrow';
  final letter = kind.startsWith('letter-');
  final sign = kind == 'wow' || kind == 'new';
  final w = tape ? 0.42 : (letter ? 0.2 : 0.3);
  return Sticker(
    id: id,
    kind: kind,
    x: 0.28 + (count % 3) * 0.06,
    y: 0.32 + (count % 4) * 0.05,
    w: w,
    h: w * aspect * (tape ? 0.27 : flat ? 0.45 : sign ? 0.5 : letter ? 1 / 0.86 : 1),
    rotation: tape ? -6 : (letter || sign ? -7 : 0),
  );
}

double _limit(double v, double lo, double hi) => math.min(hi, math.max(lo, v));

/// Moved by fractions of the page; its centre stays on the page.
Sticker moveSticker(Sticker s, double dx, double dy) =>
    s.copyWith(frac: (x: _limit(s.x + dx, -s.w / 2, 1 - s.w / 2), y: _limit(s.y + dy, -s.h / 2, 1 - s.h / 2), w: s.w, h: s.h));

/// Resized and turned about its centre.
Sticker pinchSticker(Sticker s, double scale, double turnDegrees) {
  final w = _limit(s.w * scale, stickerMinW, stickerMaxW);
  final h = s.h * w / s.w;
  var r = (s.rotation + turnDegrees) % 360;
  if (r > 180) r -= 360;
  return s.copyWith(frac: (x: s.x + (s.w - w) / 2, y: s.y + (s.h - h) / 2, w: w, h: h), rotation: (r * 10).roundToDouble() / 10);
}

/// The topmost sticker under a point given as page fractions, or null.
/// [slop] (a fraction of the page width) makes thin ones easier to hit. What
/// shows through a frame can be reached unless [solid].
Sticker? stickerAt(List<Sticker> stickers, double fx, double fy, double aspect, {double slop = 0, bool solid = false}) {
  for (final s in stickers.reversed) {
    // Into the sticker's own frame, in page widths.
    final dx = fx - (s.x + s.w / 2), dy = (fy - (s.y + s.h / 2)) / aspect;
    final a = -s.rotation * math.pi / 180;
    final x = dx * math.cos(a) - dy * math.sin(a), y = dx * math.sin(a) + dy * math.cos(a);
    final past = math.max(x.abs() - s.w / 2, y.abs() - s.h / aspect / 2); // negative inside
    if (past > slop || (s.kind == 'frame' && !solid && past < -0.04 - slop)) continue;
    return s;
  }
  return null;
}

/// Points closer than this (in page widths) add nothing to a line.
const strokeStep = 0.006;

/// Rubs out every line that passes within [reach] page widths of a point.
/// Returns the same list when none does.
List<Stroke> eraseAt(List<Stroke> drawing, double fx, double fy, double aspect, {double reach = 0.05}) {
  bool near(Stroke s) {
    final p = s.points;
    final r = reach + s.width * s.tool.width / 2;
    for (var i = 0; i < p.length; i += 2) {
      // Distance to the piece of line that ends at this point.
      final j = i == 0 ? 0 : i - 2;
      final ax = p[j], ay = p[j + 1] / aspect, bx = p[i], by = p[i + 1] / aspect;
      final px = fx, py = fy / aspect;
      final len = (bx - ax) * (bx - ax) + (by - ay) * (by - ay);
      final t = len == 0 ? 0.0 : _limit(((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / len, 0, 1);
      final dx = px - (ax + t * (bx - ax)), dy = py - (ay + t * (by - ay));
      if (dx * dx + dy * dy <= r * r) return true;
    }
    return false;
  }

  return drawing.any(near) ? [for (final s in drawing) if (!near(s)) s] : drawing;
}
