// Extra text and photo items that can go on ANY page (#93). Dart port of
// web/src/core/items.ts; same JSON.
//
// Box fields are fractions of the page width/height. The box is the on-page
// box; [PageItem.rotation] only turns the content inside it.

import 'dart:math' as math;

import 'config.dart';
import 'layout.dart';
import 'model.dart';

enum ItemKind {
  text,
  photo;

  static ItemKind parse(String key) => values.byName(key);
}

enum ItemSlot {
  full('Full'),
  top('Top'),
  bottom('Bottom'),
  left('Left'),
  right('Right');

  const ItemSlot(this.label);
  final String label;

  static ItemSlot? parse(String? key) => key == null ? null : values.byName(key);
}

/// Smallest side of an item, as a fraction of the page side.
const itemMin = 0.08;

/// Ink colours for added text; the first is the zine's usual ink.
enum ItemColor {
  ink('Black', '#1d1c22'),
  white('White', '#ffffff'),
  red('Red', '#c0392b'),
  blue('Blue', '#2f5fa8'),
  green('Green', '#2f7d54'),
  sepia('Sepia', '#8a5a2b');

  const ItemColor(this.label, this.hex);
  final String label;
  final String hex;

  static ItemColor parse(String? key) => key == null ? ink : values.byName(key);
}

typedef Frac = ({double x, double y, double w, double h});

class PageItem {
  const PageItem({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
    this.rotation = 0,
    this.slot,
    this.text = '',
    this.size = TextSize.medium,
    this.align = BlockAlign.center,
    this.font = defaultFont,
    this.color = ItemColor.ink,
    this.unbound = false,
    this.photo,
  });

  factory PageItem.fromJson(Map<String, dynamic> json) => PageItem(
        id: json['id'] as String,
        kind: ItemKind.parse(json['kind'] as String),
        x: (json['x'] as num).toDouble(),
        y: (json['y'] as num).toDouble(),
        w: (json['w'] as num).toDouble(),
        h: (json['h'] as num).toDouble(),
        rotation: (json['rotation'] as num).toInt(),
        slot: ItemSlot.parse(json['slot'] as String?),
        text: json['text'] as String? ?? '',
        size: TextSize.parse(json['size'] as String?),
        align: BlockAlign.parse(json['align'] as String?) ?? BlockAlign.center,
        font: FontId.parse(json['font'] as String?) ?? defaultFont,
        color: ItemColor.parse(json['color'] as String?),
        unbound: json['unbound'] == true,
        photo: json['photo'] == null ? null : Photo.fromJson((json['photo'] as Map).cast<String, dynamic>()),
      );

  final String id;
  final ItemKind kind;
  final double x, y, w, h;
  final int rotation; // 0, 90, 180, 270
  final ItemSlot? slot; // the preset it sits in; null = placed freely
  final String text;
  final TextSize size;
  final BlockAlign align;
  final FontId font; // text font
  final ItemColor color; // text colour
  final bool unbound; // may run past the page edge
  final Photo? photo; // null = empty photo slot

  Frac get frac => (x: x, y: y, w: w, h: h);

  PageItem copyWith({
    Frac? frac,
    int? rotation,
    ItemSlot? slot,
    bool clearSlot = false,
    String? text,
    TextSize? size,
    BlockAlign? align,
    FontId? font,
    ItemColor? color,
    bool? unbound,
    Photo? photo,
  }) =>
      PageItem(
        id: id,
        kind: kind,
        x: frac?.x ?? x,
        y: frac?.y ?? y,
        w: frac?.w ?? w,
        h: frac?.h ?? h,
        rotation: rotation ?? this.rotation,
        slot: clearSlot ? null : (slot ?? this.slot),
        text: text ?? this.text,
        size: size ?? this.size,
        align: align ?? this.align,
        font: font ?? this.font,
        color: color ?? this.color,
        unbound: unbound ?? this.unbound,
        photo: photo ?? this.photo,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'kind': kind.name,
        'x': x,
        'y': y,
        'w': w,
        'h': h,
        'rotation': rotation,
        if (slot != null) 'slot': slot!.name,
        if (kind == ItemKind.text) ...{'text': text, 'size': size.key, 'align': align.key},
        if (kind == ItemKind.text && font != defaultFont) 'font': font.key,
        if (kind == ItemKind.text && color != ItemColor.ink) 'color': color.name,
        if (unbound) 'unbound': true,
        if (kind == ItemKind.photo) 'photo': photo?.toJson(),
      };
}

/// A preset box inside the page's safe margin.
Frac slotFrac(ItemSlot slot, double pageW, double pageH) {
  final m = pageMargin(pageW);
  final gap = m / 2;
  final W = pageW - 2 * m;
  final H = pageH - 2 * m;
  final halfW = (W - gap) / 2;
  final halfH = (H - gap) / 2;
  final b = switch (slot) {
    ItemSlot.full => Box(x: m, y: m, w: W, h: H),
    ItemSlot.top => Box(x: m, y: m, w: W, h: halfH),
    ItemSlot.bottom => Box(x: m, y: m + halfH + gap, w: W, h: halfH),
    ItemSlot.left => Box(x: m, y: m, w: halfW, h: H),
    ItemSlot.right => Box(x: m + halfW + gap, y: m, w: halfW, h: H),
  };
  return (x: b.x / pageW, y: b.y / pageH, w: b.w / pageW, h: b.h / pageH);
}

/// Where a newly added free item lands: centred.
Frac freeFrac(ItemKind kind) =>
    kind == ItemKind.text ? (x: 0.15, y: 0.4, w: 0.7, h: 0.2) : (x: 0.2, y: 0.25, w: 0.6, h: 0.5);

Box itemBox(PageItem it, double pageW, double pageH) => Box(x: it.x * pageW, y: it.y * pageH, w: it.w * pageW, h: it.h * pageH);

/// The content box, centred on the item's centre, before rotation.
Box contentBox(PageItem it, double pageW, double pageH) {
  final b = itemBox(it, pageW, pageH);
  final turned = it.rotation % 180 != 0;
  final w = turned ? b.h : b.w;
  final h = turned ? b.w : b.h;
  return Box(x: -w / 2, y: -h / 2, w: w, h: h);
}

double _clamp(double v, double lo, double hi) => math.min(hi, math.max(lo, v));

/// Move by fractions of the page. Kept inside the page, or ([inside] false) an
/// item may hang off the edge as long as its centre stays on the page.
Frac moveFrac(Frac f, double dx, double dy, {bool inside = false}) => (
      x: inside ? _clamp(f.x + dx, 0, 1 - f.w) : _clamp(f.x + dx, -f.w / 2, 1 - f.w / 2),
      y: inside ? _clamp(f.y + dy, 0, 1 - f.h) : _clamp(f.y + dy, -f.h / 2, 1 - f.h / 2),
      w: f.w,
      h: f.h,
    );

/// Snap a dragged box to the page centre when its own centre is within the
/// tolerance (fractions of the page). `vertical` / `horizontal` say which guide
/// line to show.
({Frac frac, bool vertical, bool horizontal}) snapToCentre(Frac f, double tolX, double tolY) {
  final vertical = (f.x + f.w / 2 - 0.5).abs() <= tolX;
  final horizontal = (f.y + f.h / 2 - 0.5).abs() <= tolY;
  return (
    frac: (x: vertical ? (1 - f.w) / 2 : f.x, y: horizontal ? (1 - f.h) / 2 : f.y, w: f.w, h: f.h),
    vertical: vertical,
    horizontal: horizontal,
  );
}

/// Resize from the bottom-right corner; [inside] stops at the page edge.
Frac resizeFrac(Frac f, double dw, double dh, {bool inside = false}) {
  final maxW = inside ? math.max(itemMin, 1 - f.x) : 1.0;
  final maxH = inside ? math.max(itemMin, 1 - f.y) : 1.0;
  return (x: f.x, y: f.y, w: _clamp(f.w + dw, itemMin, maxW), h: _clamp(f.h + dh, itemMin, maxH));
}

/// Pull a box that hangs off the page back inside it.
Frac fitInside(Frac f) {
  final w = _clamp(f.w, itemMin, 1);
  final h = _clamp(f.h, itemMin, 1);
  return (x: _clamp(f.x, 0, 1 - w), y: _clamp(f.y, 0, 1 - h), w: w, h: h);
}

/// The topmost item under a point given as page fractions, or null.
PageItem? itemAt(List<PageItem> items, double fx, double fy) {
  for (final it in items.reversed) {
    if (fx >= it.x && fx <= it.x + it.w && fy >= it.y && fy <= it.y + it.h) return it;
  }
  return null;
}
