import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/editing/text_rules.dart';

void main() {
  group('printable characters (D13f)', () {
    test('ASCII, Latin-1, latin-ext and common punctuation are allowed', () {
      for (final s in ['Hello, world!', 'Café crème', 'Łódź', 'it’s… 5 – 6 €', 'line\nbreak']) {
        expect(filterPrintable(s).text, s, reason: s);
        expect(filterPrintable(s).removed, isFalse);
      }
    });

    test('emoji, rupee, Devanagari and CJK are removed', () {
      final r = filterPrintable('ok 😀 ₹10 नमस्ते 你好!');
      expect(r.text, 'ok  10  !');
      expect(r.removed, isTrue);
    });

    test('tabs become spaces, other control characters go', () {
      expect(filterPrintable('a\tb').text, 'a b');
      expect(filterPrintable('a\u0007b').text, 'ab');
    });
  });
}
