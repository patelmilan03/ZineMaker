import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:zinemaker/platform/monitoring/monitoring.dart';

void main() {
  const messages = {
    // What Dart and the database really say.
    'FormatException: Unexpected character (at character 1)\nDear diary\n^': 'FormatException: Unexpected character (at character 1)',
    "PathNotFoundException: Cannot open file, path = '/data/user/0/app/beach trip.jpg' (OS Error: No such file)":
        'PathNotFoundException: Cannot open file, path = […] (OS Error: No such file)',
    'SqliteException(19): while executing, constraint failed, Causing statement: UPDATE zines SET body = ?, parameters: [Dear diary]':
        'SqliteException(19): while executing, constraint failed, Causing statement: […]',
    'Invalid argument (title): too long: "My summer"': 'Invalid argument (title): too long: […]',
    'read failed content://media/external/images/12': 'read failed [link]',
    'no room for beach-trip.HEIC': 'no room for [file]',
    'open failed /data/user/0/app/cache/beach': 'open failed [path]',
    'bad address milan@example.test': 'bad address [email]',
    "The zine doesn't exist": "The zine doesn't exist",
  };
  messages.forEach((raw, clean) => test('cleans: ${raw.split('\n').first}', () => expect(cleanMessage(raw), clean)));

  test('limits the length', () => expect(cleanMessage('x ' * 500).length, lessThanOrEqualTo(200)));

  test('keeps only what is on the list', () {
    final event = SentryEvent(
      release: 'zinemaker@v0.10.1',
      user: SentryUser(id: 'secret', email: 'secret@example.test'),
      breadcrumbs: [Breadcrumb(message: 'secret')],
      tags: {'t': 'secret'},
      // ignore: deprecated_member_use
      extra: {'x': 'secret'},
      request: SentryRequest(url: 'https://secret.test'),
      transaction: 'secret',
      message: SentryMessage('oops "secret"', template: 'secret', params: ['secret']),
      exceptions: [
        SentryException(
          type: 'StateError',
          value: 'oops "secret"',
          mechanism: Mechanism(type: 'FlutterError', handled: false, data: {'x': 'secret'}),
        ),
      ],
      contexts: Contexts(
        device: SentryDevice(name: 'secret', model: 'CPH2707', deviceUniqueIdentifier: 'secret'),
        operatingSystem: SentryOperatingSystem(name: 'Android', version: '16', rawDescription: 'secret'),
        culture: SentryCulture(timezone: 'secret'),
      )..['flutter_error_details'] = {'information': 'secret'},
    );
    final out = jsonEncode(scrubEvent(event).toJson());
    expect(out, isNot(contains('secret')));
    for (final kept in ['zinemaker@v0.10.1', 'StateError', 'CPH2707', '"16"']) {
      expect(out, contains(kept));
    }
  });

  test('sessions, install ids and unscrubbed native reports are off', () {
    final o = SentryFlutterOptions();
    configureMonitoring(o, 'https://k@o1.ingest.sentry.io/1', 'v0.10.1');
    expect(o.sendDefaultPii, isFalse);
    expect(o.enableAutoSessionTracking, isFalse);
    expect(o.enableNativeCrashHandling, isFalse);
    expect(o.anrEnabled, isFalse);
    expect(o.maxBreadcrumbs, 0);
    expect(o.beforeSend, isNotNull);
  });
}
