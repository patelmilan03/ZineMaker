import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/config.dart';
import 'package:zinemaker/platform/analytics/analytics.dart';

void main() {
  final sent = <Map<String, dynamic>>[];
  Future<void> post(Uri url, String body) async {
    expect(url.toString(), analyticsUrl);
    sent.add(jsonDecode(body) as Map<String, dynamic>);
  }

  setUp(sent.clear);

  test('an export sends its format and file type, and nothing else', () {
    Analytics(key: 'k', post: post).zineExported(format: ZineFormat.mini, file: 'pdf');
    expect(sent.single.remove('distinct_id'), matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(sent.single, {
      'api_key': 'k',
      'event': 'zine exported',
      'properties': {'platform': 'android', 'format': 'mini', 'file': 'pdf', r'$process_person_profile': false, r'$geoip_disable': true},
    });
  });

  test('two events cannot be linked to each other', () {
    Analytics(key: 'k', post: post)
      ..appOpened()
      ..zineStarted();
    expect([for (final e in sent) e['event']], ['visit', 'zine started']);
    expect(sent[0]['distinct_id'], isNot(sent[1]['distinct_id']));
  });

  test('nothing is sent without a key', () {
    Analytics(key: '', post: post).appOpened();
    expect(sent, isEmpty);
  });

  test('a failed request stays quiet', () async {
    Analytics(key: 'k', post: (_, _) => throw Exception('offline')).appOpened();
    await Future<void>.delayed(Duration.zero);
  });
}
