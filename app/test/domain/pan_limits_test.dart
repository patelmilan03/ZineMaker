import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/layout.dart';

void main() {
  test('panLimitFractions is zero when the photo fills the box exactly and grows with zoom', () {
    const slot = Box(x: 0, y: 0, w: 100, h: 100);
    const base = PhotoInput(mode: PhotoMode.fill, zoom: 1, quarter: 0, fine: 0, panX: 0, panY: 0);
    final sq = panLimitFractions(slot, base, 1000, 1000);
    expect(sq.x, closeTo(0, 1e-9));
    expect(sq.y, closeTo(0, 1e-9));
    final wide = panLimitFractions(slot, base, 2000, 1000);
    expect(wide.x, closeTo(0.5, 1e-9));
    expect(wide.y, closeTo(0, 1e-9));
    final zoomed = panLimitFractions(slot, const PhotoInput(mode: PhotoMode.fill, zoom: 2, quarter: 0, fine: 0), 1000, 1000);
    expect(zoomed.x, closeTo(0.5, 1e-9));
    expect(zoomed.y, closeTo(0.5, 1e-9));
  });
}
