// Pro templates (M8). Dart port of web/src/core/template.ts, plus a
// hand-written checker for shared/schema/template.v1.json (decision 3a:
// no JSON Schema package). Both are tested against shared/fixtures/templates.

import 'config.dart';
import 'layout.dart';
import 'model.dart';
import 'rich_text.dart';

const templateKind = 'zinemaker.template';
const templateFormatVersion = 1;
const templateNameMax = 60;

class TemplatePage {
  const TemplatePage({
    required this.photoMode,
    required this.title,
    required this.textMode,
    required this.caption,
    required this.body,
    required this.backMode,
    required this.backText,
    required this.background,
    this.textStyle,
  });

  factory TemplatePage.fromJson(Map<String, dynamic> json) => TemplatePage(
        photoMode: json['photo'] == null ? null : PhotoMode.parse((json['photo'] as Map)['mode'] as String),
        title: json['title'] as String,
        textMode: TextMode.parse(json['textMode'] as String),
        caption: json['caption'] as String,
        body: json['body'] as String,
        backMode: BackMode.parse(json['backMode'] as String),
        backText: json['backText'] as String,
        background: PageBackground.parse(json['background'] as String),
        textStyle: json['textStyle'] == null ? null : TextBlockStyle.fromJson((json['textStyle'] as Map).cast<String, dynamic>()),
      );

  /// The slot's Fill/Fit choice; null when the page had no photo.
  final PhotoMode? photoMode;
  final String title;
  final TextMode textMode;
  final String caption;
  final String body;
  final BackMode backMode;
  final String backText;
  final PageBackground background;
  final TextBlockStyle? textStyle; // alignment and font always; marks only with keepText

  Map<String, Object?> toJson() => {
        'photo': photoMode == null ? null : {'mode': photoMode!.key},
        'title': title,
        'textMode': textMode.key,
        'caption': caption,
        'body': body,
        'backMode': backMode.key,
        'backText': backText,
        'background': background.key,
        if (textStyle != null) 'textStyle': textStyle!.toJson(),
      };
}

class Template {
  const Template({
    required this.id,
    required this.name,
    required this.keepText,
    required this.format,
    required this.pageCount,
    required this.paper,
    required this.layout,
    required this.background,
    required this.pages,
  });

  /// Reads a template that already passed [templateJsonProblems].
  factory Template.fromJson(Map<String, dynamic> json) {
    final z = (json['zine'] as Map).cast<String, dynamic>();
    return Template(
      id: json['id'] as String,
      name: json['name'] as String,
      keepText: json['keepText'] as bool,
      format: ZineFormat.parse(z['format'] as String),
      pageCount: z['pageCount'] as int,
      paper: Paper.parse(z['paper'] as String),
      layout: ZineLayout.parse(z['layout'] as String),
      background: BackgroundSettings.fromJson((z['background'] as Map).cast<String, dynamic>()),
      pages: [for (final p in z['pages'] as List) TemplatePage.fromJson((p as Map).cast<String, dynamic>())],
    );
  }

  final String id;
  final String name;
  final bool keepText;
  final ZineFormat format;
  final int pageCount;
  final Paper paper;
  final ZineLayout layout;
  final BackgroundSettings background;
  final List<TemplatePage> pages;

  Map<String, Object?> toJson() => {
        'kind': templateKind,
        'formatVersion': templateFormatVersion,
        'id': id,
        'name': name,
        'keepText': keepText,
        'zine': {
          'format': format.key,
          'pageCount': pageCount,
          'paper': paper.key,
          'layout': layout.key,
          'background': background.toJson(),
          'pages': [for (final p in pages) p.toJson()],
        },
      };
}

String _templateName(Zine zine, String? name) {
  final full = (name ?? zine.name).trim();
  final n = full.length > templateNameMax ? full.substring(0, templateNameMax) : full;
  return n.isNotEmpty ? n : 'My template';
}

Template templateFromZine(Zine zine, {bool keepText = false, String? name, ModelDeps deps = const ModelDeps()}) => Template(
      id: (deps.newId ?? () => uid('t_'))(),
      name: _templateName(zine, name),
      keepText: keepText,
      format: zine.format,
      pageCount: zine.pageCount,
      paper: zine.paper,
      layout: zine.layout,
      background: zineBackground(zine),
      pages: [
        for (final p in zine.pages)
          TemplatePage(
            photoMode: p.photo?.mode,
            title: keepText ? p.title : '',
            textMode: p.textMode,
            caption: keepText ? p.caption : '',
            body: keepText ? p.body : '',
            backMode: p.backMode,
            backText: keepText ? p.backText : '',
            background: p.background,
            textStyle: cleanTextStyle(keepText ? p.textStyle : TextBlockStyle(align: p.textStyle?.align, font: p.textStyle?.font)),
          ),
      ],
    );

/// A new zine from a template (T3). Photo slots come back empty: the zine
/// model has no place for a Fill/Fit choice without a photo yet.
Zine zineFromTemplate(Template t, [ModelDeps deps = const ModelDeps()]) {
  final now = (deps.now ?? () => DateTime.now().millisecondsSinceEpoch)();
  final pages = [
    for (final p in t.pages)
      Page(
        photo: null,
        title: p.title,
        textMode: p.textMode,
        caption: p.caption,
        body: p.body,
        backMode: p.backMode,
        backText: p.backText,
        background: p.background,
        textStyle: cleanTextStyle(p.textStyle),
      ),
  ];
  final title = pages.isEmpty ? '' : pages.first.title.trim();
  return Zine(
    id: (deps.newId ?? () => uid('z'))(),
    name: title.isNotEmpty ? title : 'Untitled zine',
    nameLinked: true,
    format: t.format,
    pageCount: t.pageCount,
    paper: t.paper,
    layout: t.layout,
    background: BackgroundOverrides.of(t.background),
    pages: pages,
    createdAt: now,
    updatedAt: now,
  );
}

// ---------------------------------------------------------------- checker

/// Everything wrong with [value] as a version-1 template: the rules of
/// shared/schema/template.v1.json plus the extra checks of the web's
/// templateProblems(). Empty when it's fine.
List<String> templateJsonProblems(Object? value) {
  final out = <String>[];
  final root = _object(value, '/', const {'kind', 'formatVersion', 'id', 'name', 'keepText', 'zine'}, out);
  if (root == null) return out;
  if (root['kind'] != templateKind) out.add('/kind must be "$templateKind"');
  if (root['formatVersion'] != templateFormatVersion) out.add('/formatVersion must be $templateFormatVersion');
  final id = root['id'];
  if (id is! String || !RegExp(r'^t_[a-z0-9]{6,40}$').hasMatch(id)) out.add('/id is not a template id');
  final name = root['name'];
  if (name is! String || name.isEmpty || name.length > templateNameMax) out.add('/name must be 1-$templateNameMax characters');
  final keepText = root['keepText'];
  if (keepText is! bool) out.add('/keepText must be a boolean');

  final z = _object(root['zine'], '/zine', const {'format', 'pageCount', 'paper', 'layout', 'background', 'pages'}, out);
  if (z == null) return out;
  _oneOf(z['format'], '/zine/format', const ['mini', 'booklet'], out);
  _oneOf(z['pageCount'], '/zine/pageCount', const [8, 12, 16, 20], out);
  if (z['format'] == 'mini' && z['pageCount'] != 8) out.add('/zine/pageCount must be 8 for a mini-zine');
  _oneOf(z['paper'], '/zine/paper', const ['a4', 'letter', 'a3', 'a5'], out);
  _oneOf(z['layout'], '/zine/layout', const ['photo-left', 'text-left'], out);

  final bg = _object(z['background'], '/zine/background', const {'pattern', 'spacingMm', 'color', 'opacity', 'photoMat'}, out);
  if (bg != null) {
    _oneOf(bg['pattern'], '/zine/background/pattern', const ['none', 'squares', 'dots'], out);
    _oneOf(bg['spacingMm'], '/zine/background/spacingMm', const [3, 4, 5, 6, 8, 10], out);
    _oneOf(bg['color'], '/zine/background/color', const ['grey', 'blue', 'green', 'sepia', 'pink'], out);
    final o = bg['opacity'];
    if (o is! num || o < 0.15 || o > 1) out.add('/zine/background/opacity must be a number from 0.15 to 1');
    _oneOf(bg['photoMat'], '/zine/background/photoMat', const ['grid', 'plain'], out);
  }

  final pages = z['pages'];
  if (pages is! List || pages.length < 8 || pages.length > 20) {
    out.add('/zine/pages must be a list of 8-20 pages');
    return out;
  }
  for (var i = 0; i < pages.length; i++) {
    final at = '/zine/pages/$i';
    final p = _object(pages[i], at, const {'photo', 'title', 'textMode', 'caption', 'body', 'backMode', 'backText', 'background'}, out,
        optional: const {'textStyle'});
    if (p == null) continue;
    final photo = p['photo'];
    if (photo != null) {
      final ph = _object(photo, '$at/photo', const {'mode'}, out);
      if (ph != null) _oneOf(ph['mode'], '$at/photo/mode', const ['fill', 'fit'], out);
    }
    _string(p['title'], '$at/title', 200, out);
    _oneOf(p['textMode'], '$at/textMode', const ['caption', 'full', 'blank'], out);
    _string(p['caption'], '$at/caption', 2000, out);
    _string(p['body'], '$at/body', 8000, out);
    _oneOf(p['backMode'], '$at/backMode', const ['blank', 'text'], out);
    _string(p['backText'], '$at/backText', 2000, out);
    _oneOf(p['background'], '$at/background', const ['inherit', 'none', 'squares', 'dots'], out);
    if (keepText == false) {
      for (final k in const ['title', 'caption', 'body', 'backText']) {
        if (p[k] is String && p[k] != '') out.add('$at/$k must be empty when keepText is false');
      }
    }
    if (p.containsKey('textStyle')) _textStyle(p['textStyle'], '$at/textStyle', keepText == true, out);
  }
  if (z['pageCount'] is int && pages.length != z['pageCount']) {
    out.add('/zine/pages has ${pages.length} pages, pageCount is ${z['pageCount']}');
  }
  return out;
}

void _textStyle(Object? value, String at, bool keepText, List<String> out) {
  final st = _object(value, at, const {}, out, optional: const {'align', 'font', 'marks'});
  if (st == null) return;
  if (st.isEmpty) out.add('$at must not be empty');
  if (st.containsKey('align')) _oneOf(st['align'], '$at/align', [for (final a in BlockAlign.values) a.key], out);
  if (st.containsKey('font')) _oneOf(st['font'], '$at/font', [for (final f in FontId.values) f.key], out);
  if (!st.containsKey('marks')) return;
  if (!keepText) out.add('$at/marks must be missing when keepText is false');
  final marks = _object(st['marks'], '$at/marks', const {}, out, optional: {for (final f in TextPart.values) f.key});
  if (marks == null) return;
  if (marks.isEmpty) out.add('$at/marks must not be empty');
  for (final e in marks.entries) {
    final list = e.value;
    if (list is! List || list.isEmpty || list.length > 8000) {
      out.add('$at/marks/${e.key} must be a list of 1-8000 marks');
      continue;
    }
    for (var j = 0; j < list.length; j++) {
      final mat = '$at/marks/${e.key}/$j';
      final m = _object(list[j], mat, const {'start', 'end'}, out, optional: const {'bold', 'italic', 'underline'});
      if (m == null) continue;
      final a = m['start'], b = m['end'];
      if (a is! int || a < 0 || a > 8000) out.add('$mat/start must be an integer from 0 to 8000');
      if (b is! int || b < 1 || b > 8000) out.add('$mat/end must be an integer from 1 to 8000');
      if (m.length < 3) out.add('$mat must have bold, italic or underline');
      for (final k in const ['bold', 'italic', 'underline']) {
        if (m.containsKey(k) && m[k] != true) out.add('$mat/$k must be true');
      }
    }
  }
}

/// [value] as a map with exactly [keys] (all required) plus any of
/// [optional], nothing extra; or null.
Map<String, Object?>? _object(Object? value, String at, Set<String> keys, List<String> out, {Set<String> optional = const {}}) {
  if (value is! Map) {
    out.add('$at must be an object');
    return null;
  }
  final m = value.cast<String, Object?>();
  for (final k in keys) {
    if (!m.containsKey(k)) out.add('$at is missing "$k"');
  }
  for (final k in m.keys) {
    if (!keys.contains(k) && !optional.contains(k)) out.add('$at has an unknown field "$k"');
  }
  return m;
}

void _oneOf(Object? value, String at, List<Object> allowed, List<String> out) {
  // JSON numbers: 5 and 5.0 are the same value.
  final ok = allowed.any((a) => a is num && value is num ? a == value : a == value);
  if (!ok) out.add('$at must be one of $allowed');
}

void _string(Object? value, String at, int max, List<String> out) {
  if (value is! String || value.length > max) out.add('$at must be a string of at most $max characters');
}
