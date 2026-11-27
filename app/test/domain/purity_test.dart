// The domain layer is pure Dart: no Flutter, no dart:ui, no platform I/O
// (D10, M2 "done when"), so it ports and tests like the web core.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib/domain imports no Flutter, dart:ui or dart:io', () {
    final banned = RegExp(r'''^\s*(import|export)\s+['"](package:flutter/|package:flutter_riverpod|dart:ui|dart:io)''', multiLine: true);
    final offenders = <String>[];
    final files = Directory('lib/domain').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    for (final f in files) {
      for (final m in banned.allMatches(f.readAsStringSync())) {
        offenders.add('${f.path}: ${m.group(0)!.trim()}');
      }
    }
    expect(offenders, isEmpty);
  });
}
