// Imposition: where each zine page goes on the printed sheet.
// Dart port of web/src/core/imposition.ts (M2).
//
// Pure functions only. Inputs are (format, pageCount, paper); output is plain
// data in millimetres with a top-left origin.
// Page numbers are 1-based reading order: 1 = front cover, N = back cover.

import 'config.dart';

class Size {
  const Size({required this.widthMm, required this.heightMm});

  final double widthMm;
  final double heightMm;

  Map<String, Object?> toJson() => {'widthMm': widthMm, 'heightMm': heightMm};
}

class Cell {
  const Cell({
    required this.page,
    required this.xMm,
    required this.yMm,
    required this.widthMm,
    required this.heightMm,
    required this.rotation,
  });

  final int page;
  final double xMm;
  final double yMm;
  final double widthMm;
  final double heightMm;
  final int rotation; // 0 or 180

  Map<String, Object?> toJson() =>
      {'page': page, 'xMm': xMm, 'yMm': yMm, 'widthMm': widthMm, 'heightMm': heightMm, 'rotation': rotation};
}

class CutMark {
  const CutMark({required this.x1Mm, required this.y1Mm, required this.x2Mm, required this.y2Mm});

  final double x1Mm;
  final double y1Mm;
  final double x2Mm;
  final double y2Mm;

  String get kind => 'cut';

  Map<String, Object?> toJson() => {'kind': kind, 'x1Mm': x1Mm, 'y1Mm': y1Mm, 'x2Mm': x2Mm, 'y2Mm': y2Mm};
}

enum SideKind {
  front('front'),
  back('back');

  const SideKind(this.key);
  final String key;

  String toJson() => key;
}

class Side {
  const Side({required this.sheetIndex, required this.side, required this.cells, required this.marks});

  final int sheetIndex;
  final SideKind side;
  final List<Cell> cells;
  final List<CutMark> marks;

  Map<String, Object?> toJson() => {
        'sheetIndex': sheetIndex,
        'side': side.key,
        'cells': [for (final c in cells) c.toJson()],
        'marks': [for (final m in marks) m.toJson()],
      };
}

enum Duplex {
  singleSided('single-sided'),
  shortEdge('short-edge');

  const Duplex(this.key);
  final String key;

  String toJson() => key;
}

class Imposition {
  const Imposition({
    required this.format,
    required this.pageCount,
    required this.paper,
    required this.sheetWidthMm,
    required this.sheetHeightMm,
    required this.pageWidthMm,
    required this.pageHeightMm,
    required this.duplex,
    required this.sides,
  });

  final ZineFormat format;
  final int pageCount;
  final Paper paper;
  final double sheetWidthMm;
  final double sheetHeightMm;
  final double pageWidthMm;
  final double pageHeightMm;
  final Duplex duplex;
  final List<Side> sides;

  Map<String, Object?> toJson() => {
        'format': format.key,
        'pageCount': pageCount,
        'paper': paper.key,
        'sheetWidthMm': sheetWidthMm,
        'sheetHeightMm': sheetHeightMm,
        'pageWidthMm': pageWidthMm,
        'pageHeightMm': pageHeightMm,
        'duplex': duplex.key,
        'sides': [for (final s in sides) s.toJson()],
      };
}

/// Sheet sizes in millimetres, already landscape (width > height).
const paperSizesMm = {
  Paper.a4: Size(widthMm: 297, heightMm: 210),
  Paper.letter: Size(widthMm: 279.4, heightMm: 215.9), // 11 x 8.5 in
  Paper.a3: Size(widthMm: 420, heightMm: 297),
  Paper.a5: Size(widthMm: 210, heightMm: 148),
};

Size sheetSize(Paper paper) {
  final size = paperSizesMm[paper]!;
  return Size(widthMm: size.widthMm, heightMm: size.heightMm);
}

/// Size of one finished zine page (portrait) for a format on a paper.
Size pageSize(ZineFormat format, Paper paper) {
  final sheet = sheetSize(paper);
  return switch (format) {
    // 4 columns x 2 rows on one side of the sheet.
    ZineFormat.mini => Size(widthMm: sheet.widthMm / 4, heightMm: sheet.heightMm / 2),
    // Each sheet side holds two pages; folded in half along the short axis.
    ZineFormat.booklet => Size(widthMm: sheet.widthMm / 2, heightMm: sheet.heightMm),
  };
}

/// A page count from JSON or user input: must be a whole number.
int parsePageCount(num pageCount) {
  if (pageCount is! int && pageCount != pageCount.truncate()) {
    throw ArgumentError('Page count must be a whole number');
  }
  return pageCount.toInt();
}

void validatePageCount(ZineFormat format, int pageCount) {
  switch (format) {
    case ZineFormat.mini:
      if (pageCount != 8) throw ArgumentError('A mini-zine always has 8 pages');
    case ZineFormat.booklet:
      if (pageCount < 4 || pageCount % 4 != 0) {
        throw ArgumentError('A booklet needs a page count that is a multiple of 4');
      }
  }
}

/// Mini-zine: one landscape sheet, single-sided, 2 rows x 4 columns.
///   Top row (rotated 180°), left to right: 5, 4, 3, 2
///   Bottom row, left to right:             6, 7, 8, 1
/// Cut: horizontal centre line across the middle two columns only.
Imposition imposeMini(Paper paper) {
  final sheet = sheetSize(paper);
  final page = pageSize(ZineFormat.mini, paper);
  const topRow = [5, 4, 3, 2];
  const bottomRow = [6, 7, 8, 1];
  final cells = <Cell>[
    for (var col = 0; col < 4; col++)
      Cell(page: topRow[col], xMm: col * page.widthMm, yMm: 0, widthMm: page.widthMm, heightMm: page.heightMm, rotation: 180),
    for (var col = 0; col < 4; col++)
      Cell(
        page: bottomRow[col],
        xMm: col * page.widthMm,
        yMm: page.heightMm,
        widthMm: page.widthMm,
        heightMm: page.heightMm,
        rotation: 0,
      ),
  ];
  final cut = CutMark(x1Mm: page.widthMm, y1Mm: sheet.heightMm / 2, x2Mm: page.widthMm * 3, y2Mm: sheet.heightMm / 2);
  return Imposition(
    format: ZineFormat.mini,
    pageCount: 8,
    paper: paper,
    sheetWidthMm: sheet.widthMm,
    sheetHeightMm: sheet.heightMm,
    pageWidthMm: page.widthMm,
    pageHeightMm: page.heightMm,
    duplex: Duplex.singleSided,
    sides: [Side(sheetIndex: 0, side: SideKind.front, cells: cells, marks: [cut])],
  );
}

/// Saddle-stitched booklet: N pages (multiple of 4) on N/4 landscape sheets,
/// two pages per side. For sheet i (from 0):
///   front: left = N - 2i,  right = 1 + 2i
///   back:  left = 2 + 2i,  right = N - 1 - 2i
/// Sides are returned in print order: s0 front, s0 back, s1 front, ...
/// Print double-sided, flip on short edge.
Imposition imposeBooklet(int pageCount, Paper paper) {
  validatePageCount(ZineFormat.booklet, pageCount);
  final sheet = sheetSize(paper);
  final page = pageSize(ZineFormat.booklet, paper);
  final sheets = pageCount ~/ 4;
  Cell cell(int pageNumber, int col) =>
      Cell(page: pageNumber, xMm: col * page.widthMm, yMm: 0, widthMm: page.widthMm, heightMm: page.heightMm, rotation: 0);
  final sides = <Side>[
    for (var i = 0; i < sheets; i++) ...[
      Side(sheetIndex: i, side: SideKind.front, cells: [cell(pageCount - 2 * i, 0), cell(1 + 2 * i, 1)], marks: const []),
      Side(sheetIndex: i, side: SideKind.back, cells: [cell(2 + 2 * i, 0), cell(pageCount - 1 - 2 * i, 1)], marks: const []),
    ],
  ];
  return Imposition(
    format: ZineFormat.booklet,
    pageCount: pageCount,
    paper: paper,
    sheetWidthMm: sheet.widthMm,
    sheetHeightMm: sheet.heightMm,
    pageWidthMm: page.widthMm,
    pageHeightMm: page.heightMm,
    duplex: Duplex.shortEdge,
    sides: sides,
  );
}

/// Entry point: format + page count + paper in, sheet positions out.
Imposition impose(ZineFormat format, int pageCount, Paper paper) {
  validatePageCount(format, pageCount);
  return format == ZineFormat.mini ? imposeMini(paper) : imposeBooklet(pageCount, paper);
}

/// Number of physical sheets needed.
int sheetCount(ZineFormat format, int pageCount) {
  validatePageCount(format, pageCount);
  return format == ZineFormat.mini ? 1 : pageCount ~/ 4;
}

/// Reading spreads for the editor strip: [[1], [2,3], [4,5], ..., [N]].
/// Same for both formats (a folded mini-zine reads like a tiny booklet).
List<List<int>> readingSpreads(int pageCount) => [
      [1],
      for (var p = 2; p < pageCount; p += 2) [p, p + 1],
      [pageCount],
    ];

class Leaf {
  const Leaf({required this.front, required this.back});

  final int front;
  final int back;

  Map<String, Object?> toJson() => {'front': front, 'back': back};
}

/// Leaves of the folded zine for the 3D preview: leaf k has page 2k+1 on its
/// front and 2k+2 on its back. Leaf 0 front = cover, last leaf back = back cover.
List<Leaf> leaves(int pageCount) => [for (var k = 0; k < pageCount ~/ 2; k++) Leaf(front: 2 * k + 1, back: 2 * k + 2)];

class PrintInstructions {
  const PrintInstructions({required this.duplex, required this.steps});

  final Duplex duplex;
  final List<String> steps;

  Map<String, Object?> toJson() => {'duplex': duplex.key, 'steps': steps};
}

/// Optional "what you'll need" list for putting a printed zine together.
List<String> suppliesFor(ZineFormat format) {
  const common = ['A printer and paper', 'A ruler, to crease the folds'];
  return switch (format) {
    ZineFormat.mini => [...common, 'Scissors, for the one cut', 'A glue stick, if a corner needs sticking down'],
    ZineFormat.booklet => [
        ...common,
        'A stapler (a long-reach one is easiest)',
        'Scissors or a paper trimmer, to tidy the edges',
        'A glue stick, if a page needs sticking down',
      ],
  };
}

/// Plain-language print settings for a format.
PrintInstructions printInstructions(ZineFormat format) => switch (format) {
      ZineFormat.mini => const PrintInstructions(
          duplex: Duplex.singleSided,
          steps: [
            'Print on one side only, landscape.',
            'Scale: 100% / Actual size (turn off "Fit to page").',
          ],
        ),
      ZineFormat.booklet => const PrintInstructions(
          duplex: Duplex.shortEdge,
          steps: [
            'Print double-sided, "flip on short edge", landscape.',
            'Scale: 100% / Actual size (turn off "Fit to page").',
            'Keep the sheets in the order they print.',
          ],
        ),
    };
