// Loads the shared fixtures written by the web core (D2b) and compares
// Dart results with them using the D11f tolerance rule.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `flutter test` runs with app/ as the working directory.
const fixturesDir = '../shared/fixtures';

class FixtureCase {
  FixtureCase(this.name, this.fn, this.input, this.expected);

  final String name;
  final String fn;
  final Map<String, dynamic> input;
  final Object? expected;

  /// `{ "error": … }` means the function must throw.
  bool get expectsError => expected is Map && (expected as Map).length == 1 && (expected as Map).containsKey('error');
}

List<FixtureCase> loadFixture(String file) {
  final json = jsonDecode(File('$fixturesDir/$file').readAsStringSync()) as Map<String, dynamic>;
  if (json['schemaVersion'] != 1) throw StateError('$file: unsupported fixture schema ${json['schemaVersion']}');
  return [
    for (final c in json['cases'] as List)
      FixtureCase(
        c['name'] as String,
        c['fn'] as String,
        (c['input'] as Map?)?.cast<String, dynamic>() ?? const {},
        c['expected'],
      ),
  ];
}

/// Path of the first difference between [actual] and [expected], or null if
/// they match. Integers, strings, booleans, nulls, map keys and list lengths
/// must be equal; other numbers within 1e-9 × max(1, |expected|) (D11f).
String? jsonDiff(Object? actual, Object? expected, [String path = r'$']) {
  if (expected is num && actual is num) {
    if (expected is int && actual is int) return actual == expected ? null : '$path: $actual != $expected';
    final tol = 1e-9 * (expected.abs() > 1 ? expected.abs() : 1);
    return (actual - expected).abs() <= tol ? null : '$path: $actual != $expected';
  }
  if (expected is List) {
    if (actual is! List) return '$path: expected a list, got $actual';
    if (actual.length != expected.length) return '$path: length ${actual.length} != ${expected.length}';
    for (var i = 0; i < expected.length; i++) {
      final d = jsonDiff(actual[i], expected[i], '$path[$i]');
      if (d != null) return d;
    }
    return null;
  }
  if (expected is Map) {
    if (actual is! Map) return '$path: expected an object, got $actual';
    final ek = expected.keys.toSet();
    final ak = actual.keys.toSet();
    if (!ek.containsAll(ak) || !ak.containsAll(ek)) return '$path: keys ${ak.toList()..sort()} != ${ek.toList()..sort()}';
    for (final k in expected.keys) {
      final d = jsonDiff(actual[k], expected[k], '$path.$k');
      if (d != null) return d;
    }
    return null;
  }
  return actual == expected ? null : '$path: ${jsonEncode(actual)} != ${jsonEncode(expected)}';
}

/// Runs every case of [file] through [run]. An `fn` that [run] doesn't know
/// must throw [UnsupportedError], which fails the test: no case is skipped.
void runFixtureFile(String file, Object? Function(FixtureCase c) run) {
  final cases = loadFixture(file);
  test('$file has cases', () => expect(cases, isNotEmpty));
  for (final c in cases) {
    test(c.name, () {
      if (c.expectsError) {
        expect(() => run(c), throwsA(isNot(isA<UnsupportedError>())), reason: 'must throw');
        return;
      }
      final diff = jsonDiff(run(c), c.expected);
      expect(diff, isNull, reason: diff);
    });
  }
}

/// Converts Dart results (objects with toJson, enums with a key, lists, maps)
/// into plain JSON values for [jsonDiff].
Object? toPlain(Object? v) {
  if (v == null || v is num || v is String || v is bool) return v;
  if (v is List) return v.map(toPlain).toList();
  if (v is Map) return v.map((k, x) => MapEntry(k.toString(), toPlain(x)));
  // ignore: avoid_dynamic_calls
  return toPlain((v as dynamic).toJson());
}

Never unknownFn(FixtureCase c) => throw UnsupportedError('No Dart dispatcher for fn "${c.fn}" (${c.name})');
