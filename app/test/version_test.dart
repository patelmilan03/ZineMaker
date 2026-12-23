import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/version.dart';

void main() {
  test('About shows the version in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.split(':').last.trim(), appVersion);
  });
}
