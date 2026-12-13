import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/domain/core/layout.dart' show PageRole;
import 'package:zinemaker/domain/core/model.dart';

void main() {
  test('the full-screen photos template makes every page a full-bleed photo, covers included', () {
    for (final (format, count) in const [(ZineFormat.mini, 8), (ZineFormat.booklet, 12)]) {
      final z = photoTemplate(createZine(CreateZineOptions(format: format, pageCount: count, paper: Paper.a4)));
      expect(z.isFullBleed, true);
      expect([for (var p = 1; p <= count; p++) pageRole(z, p)], [PageRole.cover, ...List.filled(count - 1, PageRole.photo)]);
    }
  });
}
