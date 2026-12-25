import 'dart:typed_data';

import 'package:zinemaker/domain/core/looks.dart';

import 'support/fixtures.dart';

void main() {
  runFixtureFile('looks.json', (c) {
    final settings = LookSettings.fromJson((c.input['settings'] as Map).cast<String, dynamic>());
    switch (c.fn) {
      case 'applyLook':
        final px = Uint8List.fromList((c.input['pixels'] as List).cast<int>());
        applyLook(px, c.input['w'] as int, c.input['h'] as int, settings);
        return px.toList();
      case 'lookKey':
        return settings.key;
      default:
        return unknownFn(c);
    }
  });
}
