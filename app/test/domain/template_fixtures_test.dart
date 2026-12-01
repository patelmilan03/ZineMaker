import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/model.dart';
import 'package:zinemaker/domain/core/template.dart';

import 'support/fixtures.dart';

ModelDeps _deps(Map<String, dynamic> i) => ModelDeps(now: () => (i['now'] as int?) ?? 0, newId: () => i['id'] as String);

List<(String, Object?)> _docs(String kind) {
  final files = Directory('$fixturesDir/templates/$kind').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return [for (final f in files) (f.uri.pathSegments.last, jsonDecode(f.readAsStringSync()))];
}

void main() {
  runFixtureFile('template.json', (c) {
    final i = c.input;
    return toPlain(switch (c.fn) {
      'templateFromZine' => () {
          final o = (i['options'] as Map).cast<String, dynamic>();
          return templateFromZine(
            Zine.fromJson((i['zine'] as Map).cast<String, dynamic>()),
            keepText: (o['keepText'] as bool?) ?? false,
            name: o['name'] as String?,
            deps: _deps(i),
          );
        }(),
      'zineFromTemplate' => zineFromTemplate(Template.fromJson((i['template'] as Map).cast<String, dynamic>()), _deps(i)),
      _ => unknownFn(c),
    });
  });

  group('shared template documents', () {
    for (final (name, doc) in _docs('valid')) {
      test('accepts valid/$name', () {
        expect(templateJsonProblems(doc), isEmpty);
        // And it reads and writes back unchanged.
        expect(toPlain(Template.fromJson((doc! as Map).cast<String, dynamic>())), doc);
      });
    }
    for (final (name, doc) in _docs('invalid')) {
      test('rejects invalid/$name', () => expect(templateJsonProblems(doc), isNotEmpty));
    }
    test('there are documents to check', () {
      expect(_docs('valid'), isNotEmpty);
      expect(_docs('invalid'), isNotEmpty);
    });
  });
}
