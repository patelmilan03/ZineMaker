// A tiny PDF reader for tests: just enough to list pages, their sizes,
// content streams and image XObjects in the PDFs our builder writes.
// It is deliberately independent of the `pdf` package that wrote them.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

class PdfObj {
  PdfObj(this.num, this.dict, this.stream);

  final int num;
  final String dict;
  final Uint8List? stream; // decoded if FlateDecode and not an image

  bool get isImage => dict.contains('/Subtype/Image') || dict.contains('/Subtype /Image');
}

class PdfImageInfo {
  PdfImageInfo(this.name, this.width, this.height, this.filter);

  final String name;
  final int width;
  final int height;
  final String filter;
}

class Placement {
  Placement(this.name, this.w, this.h, this.x, this.y);

  final String name;
  final double w, h, x, y; // points, PDF origin bottom-left
}

class PdfPageInfo {
  PdfPageInfo(this.widthPt, this.heightPt, this.content, this.images);

  final double widthPt;
  final double heightPt;
  final String content; // all content streams, decoded, joined
  final Map<String, PdfImageInfo> images; // by resource name

  static final _place = RegExp(r'q ([-\d.]+) 0 0 ([-\d.]+) ([-\d.]+) ([-\d.]+) cm (/\w+) Do Q');

  List<Placement> get placements => [
        for (final m in _place.allMatches(content))
          Placement(m[5]!, double.parse(m[1]!), double.parse(m[2]!), double.parse(m[3]!), double.parse(m[4]!)),
      ];
}

class PdfFile {
  PdfFile._(this.objects, this.pages, this.info);

  final Map<int, PdfObj> objects;
  final List<PdfPageInfo> pages;
  final String info;

  static final _objStart = RegExp(r'(\d+) 0 obj');

  factory PdfFile.parse(Uint8List bytes) {
    final text = latin1.decode(bytes);
    final objects = <int, PdfObj>{};
    for (final m in _objStart.allMatches(text)) {
      final n = int.parse(m[1]!);
      var i = m.end;
      while (text[i] != '<' && text[i] != '[' && !text.startsWith('endobj', i)) {
        i++;
      }
      if (text[i] != '<') continue;
      final end = _matchDict(text, i);
      final dict = text.substring(i, end);
      var j = end;
      while (j < text.length && (text[j] == ' ' || text[j] == '\r' || text[j] == '\n')) {
        j++;
      }
      Uint8List? stream;
      if (text.startsWith('stream', j)) {
        j += 'stream'.length;
        if (text[j] == '\r') j++;
        if (text[j] == '\n') j++;
        final len = int.parse(RegExp(r'/Length\s*(\d+)').firstMatch(dict)![1]!);
        stream = bytes.sublist(j, j + len);
        final isImage = dict.contains('/Image');
        if (!isImage && dict.contains('/FlateDecode')) stream = Uint8List.fromList(zlib.decode(stream));
      }
      objects[n] = PdfObj(n, dict, stream);
    }
    // Objects packed into object streams (PDF 1.5 /ObjStm): "num offset" pairs, then the objects.
    for (final os in objects.values.where((o) => o.dict.contains('/ObjStm')).toList()) {
      final body = latin1.decode(os.stream!);
      final count = int.parse(RegExp(r'/N\s*(\d+)').firstMatch(os.dict)![1]!);
      final first = int.parse(RegExp(r'/First\s*(\d+)').firstMatch(os.dict)![1]!);
      final header = body.substring(0, first).trim().split(RegExp(r'\s+')).map(int.parse).toList();
      for (var i = 0; i < count; i++) {
        final start = first + header[2 * i + 1];
        final end = i + 1 < count ? first + header[2 * i + 3] : body.length;
        final objText = body.substring(start, end).trim();
        if (objText.startsWith('<<')) objects[header[2 * i]] = PdfObj(header[2 * i], objText.substring(0, _matchDict(objText, 0)), null);
      }
    }

    int ref(String s) => int.parse(RegExp(r'(\d+) 0 R').firstMatch(s)![1]!);
    final root = objects.values.firstWhere((o) => o.dict.contains('/Type/Pages') || o.dict.contains('/Type /Pages'));
    final kids = RegExp(r'/Kids\s*\[([^\]]*)\]').firstMatch(root.dict)![1]!;
    final pages = <PdfPageInfo>[];
    for (final k in RegExp(r'(\d+) 0 R').allMatches(kids)) {
      final page = objects[int.parse(k[1]!)]!.dict;
      final box = RegExp(r'/MediaBox\s*\[\s*([-\d.]+)\s+([-\d.]+)\s+([-\d.]+)\s+([-\d.]+)\s*\]').firstMatch(page)!;
      final contentsField = RegExp(r'/Contents\s*(\[[^\]]*\]|\d+ 0 R)').firstMatch(page)![1]!;
      final content = [
        for (final c in RegExp(r'(\d+) 0 R').allMatches(contentsField)) latin1.decode(objects[int.parse(c[1]!)]!.stream ?? Uint8List(0)),
      ].join('\n');
      final images = <String, PdfImageInfo>{};
      final xo = RegExp(r'/XObject\s*<<([^>]*)>>').firstMatch(page);
      if (xo != null) {
        for (final e in RegExp(r'(/\w+)\s*(\d+) 0 R').allMatches(xo[1]!)) {
          final o = objects[int.parse(e[2]!)]!;
          int num(String key) => int.parse(RegExp('/$key\\s*(\\d+)').firstMatch(o.dict)![1]!);
          images[e[1]!] = PdfImageInfo(e[1]!, num('Width'), num('Height'), RegExp(r'/Filter\s*(/\w+)').firstMatch(o.dict)?[1] ?? '');
        }
      }
      pages.add(PdfPageInfo(double.parse(box[3]!), double.parse(box[4]!), content, images));
    }
    final infoMatch = RegExp(r'/Info\s*(\d+) 0 R').firstMatch(text);
    return PdfFile._(objects, pages, infoMatch == null ? '' : objects[ref(infoMatch[0]!)]!.dict);
  }

  static int _matchDict(String s, int start) {
    var depth = 0;
    var i = start;
    while (i < s.length - 1) {
      if (s[i] == '<' && s[i + 1] == '<') {
        depth++;
        i += 2;
      } else if (s[i] == '>' && s[i + 1] == '>') {
        depth--;
        i += 2;
        if (depth == 0) return i;
      } else if (s[i] == '(') {
        // Skip literal strings (may contain brackets).
        var esc = false;
        i++;
        var d = 1;
        while (i < s.length && d > 0) {
          final c = s[i];
          if (esc) {
            esc = false;
          } else if (c == r'\') {
            esc = true;
          } else if (c == '(') {
            d++;
          } else if (c == ')') {
            d--;
          }
          i++;
        }
      } else {
        i++;
      }
    }
    return s.length;
  }
}
