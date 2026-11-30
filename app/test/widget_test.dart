import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';

void main() {
  test('app info has the working title and version 0.3.0', () {
    expect(app.name, 'ZineMaker');
    // Kept in sync with web's APP.version and pubspec's version (D12);
    // the shared fixture config.json checks the same value.
    expect(app.version, '0.3.0');
  });
  // The M0 skeleton screen is gone; the screens are tested in test/ui/.
}
