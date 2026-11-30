// Only characters the print font has may enter a zine (D13f).

import '../core/charset.dart';

bool isPrintable(int rune) {
  if (rune == 0x0A) return true; // line breaks in full-page text
  for (final (lo, hi) in printableRanges) {
    if (rune < lo) return false;
    if (rune <= hi) return true;
  }
  return false;
}

/// [text] with unprintable characters removed (tabs become spaces);
/// [removed] tells the editor to say why.
({String text, bool removed}) filterPrintable(String text) {
  final out = StringBuffer();
  var removed = false;
  for (final r in text.runes) {
    if (r == 0x09) {
      out.write(' ');
    } else if (r == 0x0D) {
      continue; // CRLF from a paste: keep only the LF
    } else if (isPrintable(r)) {
      out.writeCharCode(r);
    } else {
      // A variation selector or joiner belongs to the emoji already removed.
      if (r < 0x20 || (r >= 0xFE00 && r <= 0xFE0F) || r == 0x200D) {
        if (r >= 0x20) removed = true;
        continue;
      }
      removed = true;
    }
  }
  return (text: out.toString(), removed: removed);
}
