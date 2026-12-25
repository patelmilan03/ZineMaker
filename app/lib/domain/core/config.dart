// AmaaZine — app-wide configuration. Dart port of web/src/core/config.ts (M2).
// Pure Dart: no Flutter imports. The shared fixture config.json checks every
// value here against the web core.

/// Name and version, kept equal to web's APP (SemVer, D12).
class AppInfo {
  const AppInfo({required this.name, required this.version});

  final String name; // working title, rename here only
  final String version;

  Map<String, Object?> toJson() => {'name': name, 'version': version};
}

const app = AppInfo(name: 'AmaaZine', version: '0.5.0');

// ---------------------------------------------------------------------------
// Tiers. One map: feature key -> free | pro.
// The UI asks `isAllowed(key, proUnlocked)` and never hard-codes a tier.
// ---------------------------------------------------------------------------
enum Tier {
  free,
  pro;

  String toJson() => name;
}

const Map<String, Tier> tiers = {
  'format.mini': Tier.free,
  'format.booklet': Tier.free,
  'pages.8': Tier.free,
  'pages.12': Tier.pro,
  'pages.16': Tier.pro,
  'pages.20': Tier.pro,
  'paper.a4': Tier.free,
  'paper.letter': Tier.free,
  'paper.a3': Tier.pro,
  'paper.a5': Tier.pro,
  'photo.fillFit': Tier.free,
  'export.pdf': Tier.free,
  'layout.change': Tier.pro,
  'layout.swap': Tier.free,
  'layout.custom': Tier.pro,
  // Free today, planned Pro (see web/src/core/config.ts and docs/free-vs-pro.md).
  'format.folio': Tier.pro,
  'format.accordion': Tier.pro,
  'format.poster': Tier.pro,
  'layout.twoPhotos': Tier.pro,
  'layout.photoSpread': Tier.pro,
  // Page backgrounds
  'background.squares': Tier.free,
  'background.dots': Tier.pro,
  'background.photoMat': Tier.free,
  'background.spacing': Tier.pro,
  'background.color': Tier.pro,
  'background.opacity': Tier.pro,
  // Text blocks: alignment and bold/italic/underline are free; the first
  // are free; the other four fonts are Pro (change freely here). A block
  // with no font chosen keeps Courier Prime, as before.
  'text.align': Tier.free,
  'text.styles': Tier.free,
  'font.mono': Tier.pro,
  'font.sans': Tier.free,
  'font.serif': Tier.free,
  'font.hand': Tier.pro,
  'font.display': Tier.pro,
  'font.condensed': Tier.pro,
  // Account quotas (D5-T3, D6e)
  'zines.unlimited': Tier.pro,
  'exports.unlimited': Tier.pro,
};

/// Zines of their own a free user can ever create (D19). The samples don't
/// count, and deleting one doesn't give the slot back.
const freeZineLimit = 1;

/// Print-ready PDF exports a free account gets per calendar month (D6e).
const freeExportsPerMonth = 5;

/// Public keys that may sign a Pro pass (domain/core/pro.dart), by key id, as
/// base64url of the raw 32-byte Ed25519 key. Same values as web's PRO_PASS_KEYS.
/// Empty until the friend-key signer exists: with no keys, no pass is accepted.
const Map<String, String> proPassKeys = {'k1':'6NBntikswl8HgkzohZlvEXvo6UrXdZuUA2sEbLg-lK0'};

/// Where friend Pro keys are redeemed (the website's /api/v1/redeem).
const proApiBase = 'https://zinemaker-3q0.pages.dev';

/// Public keys that may sign an account Pro pass (the `entitlement` Edge
/// Function). Kept apart from the friend keys so neither kind of pass can be
/// used as the other.
const Map<String, String> accountPassKeys = {'a1': 'NVAh1voNbvI6HQYIbRNfeNs8A3VnRU6O1f5p84KYjHs'};

/// Off until there is a domain for the sending address: Supabase's own mailer
/// can't put the code in the email (docs/pro-sign-in.md).
const emailSignInEnabled = false;

/// Supabase project for Pro sign-in, and the Google "web" OAuth client it
/// trusts. All public by design.
const supabaseUrl = 'https://aajchmdnyeemjgdmjdjf.supabase.co';
const supabasePublishableKey = 'sb_publishable_X677EXiOp1vO0EW8HdHbbg_yuuPQxZT';
const googleWebClientId = '320113706930-ki0jsk8k4p535bfd30s42ogdacjvof5l.apps.googleusercontent.com';

// ZineMaker is fully free (Milan, 2026-12-16): nothing is locked and no
// feature is shown as Pro. The tier map above is kept only for the Pro pass
// and account code.
bool isAllowed(String featureKey, bool proUnlocked) => true;

bool isProFeature(String featureKey) => false;

// ---------------------------------------------------------------------------
// Formats and papers. Enums carry their JSON names (D13b).
// ---------------------------------------------------------------------------
enum ZineFormat {
  mini('mini'),
  booklet('booklet');

  const ZineFormat(this.key);
  final String key;

  static ZineFormat parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown format: $key'));

  String toJson() => key;
}

enum Paper {
  a4('a4'),
  letter('letter'),
  a3('a3'),
  a5('a5');

  const Paper(this.key);
  final String key;

  static Paper parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown paper size: $key'));

  String toJson() => key;
}

class FormatInfo {
  const FormatInfo({required this.key, required this.label, required this.pageCounts});

  final ZineFormat key;
  final String label;
  final List<int> pageCounts;

  Map<String, Object?> toJson() => {'key': key.key, 'label': label, 'pageCounts': pageCounts};
}

const formats = {
  ZineFormat.mini: FormatInfo(key: ZineFormat.mini, label: 'Mini-zine', pageCounts: [8]),
  ZineFormat.booklet: FormatInfo(key: ZineFormat.booklet, label: 'Stapled booklet', pageCounts: [4, 8, 12, 16, 20]),
};

class PaperInfo {
  const PaperInfo({required this.key, required this.label, required this.detail});

  final Paper key;
  final String label;
  final String detail;

  Map<String, Object?> toJson() => {'key': key.key, 'label': label, 'detail': detail};
}

const papers = {
  Paper.a4: PaperInfo(key: Paper.a4, label: 'A4', detail: '297 × 210 mm'),
  Paper.letter: PaperInfo(key: Paper.letter, label: 'US Letter', detail: '11 × 8.5 in'),
  Paper.a3: PaperInfo(key: Paper.a3, label: 'A3', detail: '420 × 297 mm'),
  Paper.a5: PaperInfo(key: Paper.a5, label: 'A5', detail: '210 × 148 mm'),
};

const defaultPaper = Paper.a4;

// ---------------------------------------------------------------------------
// Text limits (placeholders, tune freely).
// ---------------------------------------------------------------------------
class TextLimits {
  const TextLimits({required this.caption, required this.full, required this.title, required this.back, required this.name});

  final int caption; // short caption at the bottom of a text page
  final int full; // full-page text, auto-shrinks
  final int title; // cover title
  final int back; // back cover line
  final int name; // library name

  Map<String, Object?> toJson() => {'caption': caption, 'full': full, 'title': title, 'back': back, 'name': name};
}

const textLimits = TextLimits(caption: 140, full: 600, title: 48, back: 80, name: 60);

// ---------------------------------------------------------------------------
// Print typography. Sizes scale with page width. All values in points.
// size = clamp(pageWidthMm / divisor, min, max)
// ---------------------------------------------------------------------------
class ClampRule {
  const ClampRule({required this.divisor, required this.min, required this.max});

  final double divisor;
  final double min;
  final double max;

  Map<String, Object?> toJson() => {'divisor': divisor, 'min': min, 'max': max};
}

class FullTextRule {
  const FullTextRule({
    required this.maxDivisor,
    required this.maxMin,
    required this.maxMax,
    required this.minDivisor,
    required this.minMin,
    required this.minMax,
  });

  final double maxDivisor;
  final double maxMin;
  final double maxMax;
  final double minDivisor;
  final double minMin;
  final double minMax;

  Map<String, Object?> toJson() => {
        'maxDivisor': maxDivisor,
        'maxMin': maxMin,
        'maxMax': maxMax,
        'minDivisor': minDivisor,
        'minMin': minMin,
        'minMax': minMax,
      };
}

class TitleRule {
  const TitleRule({required this.maxDivisor, required this.maxMax, required this.minPt, required this.maxLines});

  final double maxDivisor;
  final double maxMax;
  final double minPt;
  final int maxLines;

  Map<String, Object?> toJson() => {'maxDivisor': maxDivisor, 'maxMax': maxMax, 'minPt': minPt, 'maxLines': maxLines};
}

class TypeSettings {
  const TypeSettings({
    required this.family,
    required this.fallback,
    required this.advanceEm,
    required this.lineHeight,
    required this.caption,
    required this.full,
    required this.title,
    required this.label,
    required this.back,
  });

  final String family;
  final String fallback;

  /// Courier Prime is monospaced: every glyph, regular and bold, advances
  /// 1228 units of a 2048-unit em (D11e).
  final double advanceEm;
  final double lineHeight;
  final ClampRule caption;
  final FullTextRule full;
  final TitleRule title;
  final TitleRule label; // the title on a label over a full-page photo
  final ClampRule back;

  Map<String, Object?> toJson() => {
        'family': family,
        'fallback': fallback,
        'advanceEm': advanceEm,
        'lineHeight': lineHeight,
        'caption': caption.toJson(),
        'full': full.toJson(),
        'title': title.toJson(),
        'label': label.toJson(),
        'back': back.toJson(),
      };
}

const typeSettings = TypeSettings(
  family: 'Courier Prime',
  fallback: '"Courier New", Courier, monospace',
  advanceEm: 1228 / 2048,
  lineHeight: 1.35,
  caption: ClampRule(divisor: 8, min: 8, max: 14),
  full: FullTextRule(maxDivisor: 10, maxMin: 8, maxMax: 14, minDivisor: 10, minMin: 7, minMax: 11),
  title: TitleRule(maxDivisor: 4, maxMax: 36, minPt: 9, maxLines: 3),
  label: TitleRule(maxDivisor: 2.7, maxMax: 54, minPt: 9, maxLines: 3),
  back: ClampRule(divisor: 10, min: 7, max: 11),
);

/// Full-page text size choice; scales the starting (largest) size. Missing on
/// a page = medium. Same values as web's TEXT_SIZE_SCALE.
enum TextSize {
  small('small', 0.8),
  medium('medium', 1),
  large('large', 1.3);

  const TextSize(this.key, this.scale);
  final String key;
  final double scale;

  static TextSize parse(String? key) => values.firstWhere((v) => v.key == key, orElse: () => medium);
}

// ---------------------------------------------------------------------------
// Text block styling: alignment and font, chosen per text block.
// ---------------------------------------------------------------------------
enum BlockAlign {
  left('left'),
  center('center'),
  right('right'),
  justify('justify');

  const BlockAlign(this.key);
  final String key;

  static BlockAlign? parse(String? key) => key == null ? null : values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown align: $key'));
}

/// Bundled OFL-1.1 fonts, all from @fontsource 5.3.0 (latin + latin-ext),
/// turned into TTFs by tool/make_text_fonts.py. Advance widths live in
/// font_metrics.dart so text fits exactly as on the web. 'mono' is the
/// original Courier Prime and the default.
enum FontId {
  mono('mono', 'Typewriter', 'Courier Prime', 400, 700),
  sans('sans', 'Sans', 'Inter', 400, 700),
  serif('serif', 'Serif', 'Lora', 400, 700),
  hand('hand', 'Handwritten', 'Caveat', 400, 700),
  display('display', 'Display', 'Playfair Display', 700, 900),
  condensed('condensed', 'Condensed', 'Oswald', 400, 700);

  const FontId(this.key, this.label, this.family, this.regular, this.bold);
  final String key;
  final String label;
  final String family; // Flutter family name (pubspec.yaml)
  final int regular; // weight drawn for plain text
  final int bold; // weight drawn for bold text

  String get feature => 'font.$key';

  static FontId? parse(String? key) => key == null ? null : values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown font: $key'));
}

const FontId defaultFont = FontId.mono;

/// Italic is drawn as a slant of this many em per em of height, the same on every platform.
const double italicSkew = 0.2;

/// Underline thickness and offset below the baseline, in em.
const double underlineThicknessEm = 0.06;
const double underlineOffsetEm = 0.12;

// ---------------------------------------------------------------------------
// Print + image settings.
// ---------------------------------------------------------------------------
class CutLine {
  const CutLine({required this.dash, required this.width, required this.gray});

  final List<double> dash;
  final double width;
  final double gray;

  Map<String, Object?> toJson() => {'dash': dash, 'width': width, 'gray': gray};
}

class PrintSettings {
  const PrintSettings({
    required this.dpi,
    required this.testSheetDpi,
    required this.jpegQuality,
    required this.goodDpi,
    required this.lowDpi,
    required this.cutLine,
  });

  final int dpi; // export resolution
  final int testSheetDpi; // the fold-check sheet needs no detail
  final double jpegQuality;
  final double goodDpi; // at or above: no badge
  final double lowDpi; // below: red "low res" badge; between: amber DPI badge
  final CutLine cutLine;

  Map<String, Object?> toJson() => {
        'dpi': dpi,
        'testSheetDpi': testSheetDpi,
        'jpegQuality': jpegQuality,
        'goodDpi': goodDpi,
        'lowDpi': lowDpi,
        'cutLine': cutLine.toJson(),
      };
}

const printSettings = PrintSettings(
  dpi: 300,
  testSheetDpi: 120,
  jpegQuality: 0.92,
  goodDpi: 300,
  lowDpi: 150,
  cutLine: CutLine(dash: [4, 3], width: 0.6, gray: 0.45),
);

class ImageSettings {
  const ImageSettings({required this.previewMaxEdge, required this.previewQuality, required this.acceptedTypes});

  final int previewMaxEdge; // on-screen editing copy
  final double previewQuality;
  final String acceptedTypes;

  Map<String, Object?> toJson() =>
      {'previewMaxEdge': previewMaxEdge, 'previewQuality': previewQuality, 'acceptedTypes': acceptedTypes};
}

const imageSettings = ImageSettings(previewMaxEdge: 1600, previewQuality: 0.85, acceptedTypes: 'image/*');

/// Photo transform limits.
class PhotoLimits {
  const PhotoLimits({
    required this.zoomMin,
    required this.zoomMax,
    required this.fineRotateMin,
    required this.fineRotateMax,
    required this.fitBorderRatio,
  });

  final double zoomMin;
  final double zoomMax;
  final double fineRotateMin;
  final double fineRotateMax;
  final double fitBorderRatio; // paper border in Fit mode, share of the slot's short side

  Map<String, Object?> toJson() => {
        'zoomMin': zoomMin,
        'zoomMax': zoomMax,
        'fineRotateMin': fineRotateMin,
        'fineRotateMax': fineRotateMax,
        'fitBorderRatio': fitBorderRatio,
      };
}

const photoLimits = PhotoLimits(zoomMin: 1, zoomMax: 5, fineRotateMin: -45, fineRotateMax: 45, fitBorderRatio: 0.06);

/// Colours used when drawing pages. Print uses pure white so no ink is wasted.
class PaperColors {
  const PaperColors({required this.screen, required this.print});

  final String screen;
  final String print;

  Map<String, Object?> toJson() => {'screen': screen, 'print': print};
}

const paperColor = PaperColors(screen: '#fbfaf6', print: '#ffffff');
const inkColor = '#1d1c22';

const autosaveMs = 450;

// ---------------------------------------------------------------------------
// Page backgrounds (paper styles). A zine has a default; each page can
// override the pattern. Spacing, ink and strength are zine-wide.
// ---------------------------------------------------------------------------
enum PatternKey {
  none('none'),
  squares('squares'),
  dots('dots');

  const PatternKey(this.key);
  final String key;

  static PatternKey parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown pattern: $key'));

  String toJson() => key;
}

enum InkKey {
  grey('grey'),
  blue('blue'),
  green('green'),
  sepia('sepia'),
  pink('pink');

  const InkKey(this.key);
  final String key;

  static InkKey parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown ink: $key'));

  String toJson() => key;
}

enum PhotoMat {
  grid('grid'),
  plain('plain');

  const PhotoMat(this.key);
  final String key;

  static PhotoMat parse(String key) =>
      values.firstWhere((v) => v.key == key, orElse: () => throw ArgumentError('Unknown photo mat: $key'));

  String toJson() => key;
}

class BackgroundSettings {
  const BackgroundSettings({
    required this.pattern,
    required this.spacingMm,
    required this.color,
    required this.opacity,
    required this.photoMat,
  });

  factory BackgroundSettings.fromJson(Map<String, dynamic> json) => BackgroundSettings(
        pattern: PatternKey.parse(json['pattern'] as String),
        spacingMm: (json['spacingMm'] as num).toDouble(),
        color: InkKey.parse(json['color'] as String),
        opacity: (json['opacity'] as num).toDouble(),
        photoMat: PhotoMat.parse(json['photoMat'] as String),
      );

  final PatternKey pattern;
  final double spacingMm;
  final InkKey color;
  final double opacity;
  final PhotoMat photoMat;

  BackgroundSettings copyWith({PatternKey? pattern, double? spacingMm, InkKey? color, double? opacity, PhotoMat? photoMat}) =>
      BackgroundSettings(
        pattern: pattern ?? this.pattern,
        spacingMm: spacingMm ?? this.spacingMm,
        color: color ?? this.color,
        opacity: opacity ?? this.opacity,
        photoMat: photoMat ?? this.photoMat,
      );

  Map<String, Object?> toJson() =>
      {'pattern': pattern.key, 'spacingMm': spacingMm, 'color': color.key, 'opacity': opacity, 'photoMat': photoMat.key};
}

class PatternInfo {
  const PatternInfo({required this.key, required this.label, required this.feature});

  final PatternKey key;
  final String label;
  final String? feature;

  Map<String, Object?> toJson() => {'key': key.key, 'label': label, 'feature': feature};
}

class InkInfo {
  const InkInfo({required this.label, required this.hex});

  final String label;
  final String hex;

  Map<String, Object?> toJson() => {'label': label, 'hex': hex};
}

class BackgroundConfig {
  const BackgroundConfig({
    required this.patterns,
    required this.defaults,
    required this.spacingOptionsMm,
    required this.colors,
    required this.opacityMin,
    required this.opacityMax,
    required this.lineMm,
    required this.dotMm,
  });

  final Map<PatternKey, PatternInfo> patterns;

  /// The free tier always prints with these values.
  final BackgroundSettings defaults;
  final List<double> spacingOptionsMm;
  final Map<InkKey, InkInfo> colors;
  final double opacityMin;
  final double opacityMax;
  final double lineMm; // square grid line weight
  final double dotMm; // dot diameter

  Map<String, Object?> toJson() => {
        'patterns': {for (final e in patterns.entries) e.key.key: e.value.toJson()},
        'defaults': defaults.toJson(),
        'spacingOptionsMm': spacingOptionsMm,
        'colors': {for (final e in colors.entries) e.key.key: e.value.toJson()},
        'opacityMin': opacityMin,
        'opacityMax': opacityMax,
        'lineMm': lineMm,
        'dotMm': dotMm,
      };
}

const background = BackgroundConfig(
  patterns: {
    PatternKey.none: PatternInfo(key: PatternKey.none, label: 'Plain', feature: null),
    PatternKey.squares: PatternInfo(key: PatternKey.squares, label: 'Squares', feature: 'background.squares'),
    PatternKey.dots: PatternInfo(key: PatternKey.dots, label: 'Dots', feature: 'background.dots'),
  },
  defaults: BackgroundSettings(pattern: PatternKey.none, spacingMm: 5, color: InkKey.grey, opacity: 0.55, photoMat: PhotoMat.grid),
  spacingOptionsMm: [3, 4, 5, 6, 8, 10],
  colors: {
    InkKey.grey: InkInfo(label: 'Grey', hex: '#8f8d9c'),
    InkKey.blue: InkInfo(label: 'Blue', hex: '#4f86c9'),
    InkKey.green: InkInfo(label: 'Green', hex: '#4f9a72'),
    InkKey.sepia: InkInfo(label: 'Sepia', hex: '#a2774e'),
    InkKey.pink: InkInfo(label: 'Pink', hex: '#d0668f'),
  },
  opacityMin: 0.15,
  opacityMax: 1,
  lineMm: 0.12,
  dotMm: 0.5,
);
