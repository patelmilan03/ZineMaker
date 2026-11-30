// Fold and format diagrams, ported from the demo's diagrams.js: static SVG
// strings (no user data inside), drawn with flutter_svg. The booklet steps
// are the native fold help (D4c); mini-zines also get them as the fallback
// when the 3D tutorial can't run.

const _ink = '#23222b';
const _soft = '#8a86a3';
const _cut = '#c8553d';
const _paper = '#ffffff';

String _wrap(String vb, String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$vb" fill="none" stroke-linecap="round" stroke-linejoin="round">$body</svg>';

String _arrow(num x1, num y, num x2) => '<path d="M$x1 ${y}H${x2}m-5-4 5 4-5 4" stroke="$_soft" stroke-width="2"/>';

// ---------------------------------------------------------------- cards

String miniCardDiagram() {
  const nums = [
    ('5', 20, 27, 180), ('4', 39.5, 27, 180), ('3', 59, 27, 180), ('2', 78.5, 27, 180), //
    ('6', 20, 53, 0), ('7', 39.5, 53, 0), ('8', 59, 53, 0), ('1', 78.5, 53, 0),
  ];
  final text = nums
      .map((n) =>
          '<text x="${n.$2}" y="${n.$3 + 3}" font-size="8" font-family="Nunito" font-weight="700" fill="$_soft" text-anchor="middle" transform="rotate(${n.$4} ${n.$2} ${n.$3})">${n.$1}</text>')
      .join();
  return _wrap(
    '0 0 132 80',
    '<rect x="10.5" y="14.5" width="78" height="51" rx="2" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>'
        '<path d="M30 14.5v51M49.5 14.5v51M69 14.5v51M10.5 40h78" stroke="$_soft" stroke-width="1" stroke-dasharray="2.5 2.5"/>'
        '<path d="M30 40h39" stroke="$_cut" stroke-width="2.2"/>'
        '$text${_arrow(94, 40, 106)}'
        '<rect x="111" y="28" width="14" height="22" rx="1.5" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>'
        '<path d="M111 28v22" stroke="$_ink" stroke-width="2.4"/>',
  );
}

String bookletCardDiagram() => _wrap(
      '0 0 132 80',
      '<rect x="16.5" y="20.5" width="72" height="48" rx="2" fill="$_paper" stroke="$_soft" stroke-width="1.4"/>'
          '<rect x="10.5" y="14.5" width="72" height="48" rx="2" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>'
          '<path d="M46.5 14.5v48" stroke="$_soft" stroke-width="1" stroke-dasharray="2.5 2.5"/>'
          '${_arrow(94, 40, 106)}'
          '<rect x="110.5" y="24.5" width="17" height="27" rx="1.5" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>'
          '<path d="M110.5 24.5v27" stroke="$_ink" stroke-width="2.4"/>'
          '<path d="M110.5 30v3.5M110.5 42.5V46" stroke="$_cut" stroke-width="3"/>',
    );

String soonDiagram(String kind) => switch (kind) {
      'accordion' => _wrap(
          '0 0 132 80',
          '<path d="M14 22 34 14v52l-20 8zM34 14l20 8v52l-20-8M54 22l20-8v52l-20 8M74 14l20 8v52l-20-8M94 22l20-8v52l-20 8" fill="$_paper" stroke="$_soft" stroke-width="1.5"/>',
        ),
      'poster' => _wrap(
          '0 0 132 80',
          '<rect x="22.5" y="10.5" width="87" height="59" rx="2" fill="$_paper" stroke="$_soft" stroke-width="1.5"/>'
              '<path d="M66 10.5v59M22.5 40h87M44 10.5v59M88 10.5v59" stroke="$_soft" stroke-width="1" stroke-dasharray="2.5 2.5"/>',
        ),
      _ => _wrap(
          '0 0 132 80',
          '<rect x="40.5" y="12.5" width="26" height="56" rx="1.5" fill="$_paper" stroke="$_soft" stroke-width="1.5"/>'
              '<rect x="66.5" y="12.5" width="26" height="56" rx="1.5" fill="$_paper" stroke="$_soft" stroke-width="1.5"/>'
              '<path d="M66.5 12.5v56" stroke="$_soft" stroke-width="2.5"/>',
        ),
    };

// ---------------------------------------------------------------- how to fold

String _sheet(num x, num y, num w, num h) =>
    '<rect x="$x" y="$y" width="$w" height="$h" rx="2" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>';
String _dash(String d) => '<path d="$d" stroke="$_soft" stroke-width="1.1" stroke-dasharray="3 3"/>';
String _curve(String d) => '<path d="$d" stroke="$_cut" stroke-width="1.8"/>';

class FoldStep {
  const FoldStep(this.title, this.text, this.svg);
  final String title;
  final String text;
  final String svg;
}

final _miniSteps = [
  FoldStep(
    'Fold the long way',
    'Print on one side only. Fold the sheet in half top edge to bottom edge, crease well, then unfold.',
    _wrap('0 0 160 100', '${_sheet(20.5, 18.5, 119, 64)}${_dash('M20.5 50.5h119')}${_curve('M142 22c12 8 12 48 0 56m0 0-1-6m1 6 6-2')}'),
  ),
  FoldStep(
    'Make eight panels',
    'Fold it in half the short way, then in half again. Open it out: you now have 8 panels.',
    _wrap('0 0 160 100', '${_sheet(20.5, 18.5, 119, 64)}${_dash('M50.25 18.5v64M80 18.5v64M109.75 18.5v64M20.5 50.5h119')}'),
  ),
  FoldStep(
    'Cut the middle',
    'Fold in half the short way again. From the folded edge, cut along the centre crease to the next fold — only through the two middle panels (the dashed line on your print).',
    _wrap(
      '0 0 160 100',
      '${_sheet(50.5, 18.5, 60, 64)}<path d="M50.5 18.5v64" stroke="$_ink" stroke-width="3"/>${_dash('M80.25 18.5v64')}'
          '<path d="M50.5 50.5h29.75" stroke="$_cut" stroke-width="2.4" stroke-dasharray="4 3"/>'
          '<circle cx="90" cy="47" r="3.2" stroke="$_cut" stroke-width="1.6"/><circle cx="90" cy="55" r="3.2" stroke="$_cut" stroke-width="1.6"/>',
    ),
  ),
  FoldStep(
    'Fold into a booklet',
    'Open the sheet, fold it the long way, and push the two ends together so the slit opens into a cross. Flatten it with page 1, the cover, on the front.',
    _wrap(
      '0 0 160 100',
      '<path d="M80 14v72M44 50h72" stroke="$_ink" stroke-width="1.6"/>'
          '<path d="M80 14l-14 18v36l14 18M80 14l14 18v36l-14 18M44 50l18-10h36l18 10-18 10H62z" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>'
          '${_curve('M26 50h10m-4-4 4 4-4 4M134 50h-10m4-4-4 4 4 4')}',
    ),
  ),
];

final _bookletSteps = [
  FoldStep(
    'Print both sides',
    'Print double-sided with "flip on short edge", landscape, at 100% (turn off "Fit to page").',
    _wrap(
      '0 0 160 100',
      '${_sheet(24.5, 22.5, 90, 58)}<path d="M69.5 22.5v58" stroke="$_soft" stroke-dasharray="3 3"/>${_curve('M120 30c14 6 14 38 0 44m0 0 1-6m-1 6 6 1')}'
          '<text x="47" y="56" font-size="14" font-family="Nunito" font-weight="800" fill="$_soft" text-anchor="middle">8</text>'
          '<text x="92" y="56" font-size="14" font-family="Nunito" font-weight="800" fill="$_ink" text-anchor="middle">1</text>',
    ),
  ),
  FoldStep(
    'Stack in print order',
    'Keep the sheets in the order they print, with page 1 facing up on top.',
    _wrap(
      '0 0 160 100',
      '${_sheet(40.5, 34.5, 90, 54)}${_sheet(34.5, 26.5, 90, 54)}${_sheet(28.5, 18.5, 90, 54)}'
          '<text x="96" y="50" font-size="14" font-family="Nunito" font-weight="800" fill="$_ink" text-anchor="middle">1</text>',
    ),
  ),
  FoldStep(
    'Fold the stack',
    'Fold the whole stack in half so page 1 ends up on the outside. Crease firmly along the spine.',
    _wrap(
      '0 0 160 100',
      '<path d="M80 18v66" stroke="$_ink" stroke-width="2.4"/><path d="M80 18 120 24v60l-40-0z" fill="$_paper" stroke="$_ink" stroke-width="1.6"/>'
          '<path d="M80 18 46 30v52l34 2z" fill="$_paper" stroke="$_soft" stroke-width="1.4"/>${_curve('M40 26c-10 10-6 30 6 40')}',
    ),
  ),
  FoldStep(
    'Staple the fold',
    'Open it flat and put two staples through the fold, about a quarter of the way in from each end. Close it, and trim the edges if you like.',
    _wrap(
      '0 0 160 100',
      '${_sheet(34.5, 18.5, 91, 64)}<path d="M80 18.5v64" stroke="$_soft" stroke-dasharray="3 3"/><path d="M80 30v10M80 61v10" stroke="$_cut" stroke-width="3.4"/>',
    ),
  ),
];

List<FoldStep> foldSteps({required bool mini}) => mini ? _miniSteps : _bookletSteps;
