// Anonymous counts (PostHog), off unless a project key is passed at build time
// (`--dart-define=POSTHOG_KEY=...`, set by the release workflow).
//
// Sent: which of the three events below happened, "android", and for an export
// the zine's format and the file type. Never sent: an id that lasts beyond the
// one event, zine names, words, photos or anything about the phone. Nothing is
// stored. Without a connection the count is simply lost.
//
// The rules here and in web/src/app/analytics.ts are the same, and the privacy
// page describes them: change all three together.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../../domain/core/config.dart' show ZineFormat;

const _key = String.fromEnvironment('POSTHOG_KEY');

/// PostHog's EU servers.
const analyticsUrl = 'https://eu.i.posthog.com/i/v0/e/';

typedef AnalyticsPost = Future<void> Function(Uri url, String body);

class Analytics {
  const Analytics({this.key = _key, this.post = _httpPost});
  final String key;
  final AnalyticsPost post;

  void appOpened() => _count('visit');

  void zineStarted() => _count('zine started');

  /// [file] is pdf, jpeg or png. Printing from the phone is a pdf.
  void zineExported({required ZineFormat format, required String file}) =>
      _count('zine exported', {'format': format.name, 'file': file});

  /// Never throws and never waits: a lost count is fine.
  void _count(String event, [Map<String, String> details = const {}]) {
    if (key.isEmpty) return;
    final body = jsonEncode({
      'api_key': key,
      'event': event,
      'distinct_id': _onceId(), // PostHog needs one; new every time, so events can't be joined up
      'properties': {
        'platform': 'android',
        ...details,
        r'$process_person_profile': false,
        r'$geoip_disable': true, // no location worked out from the IP address
      },
    });
    unawaited(Future.sync(() => post(Uri.parse(analyticsUrl), body)).catchError((Object _) {}));
  }
}

String _onceId() {
  final r = Random.secure();
  return [for (var i = 0; i < 16; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

Future<void> _httpPost(Uri url, String body) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final req = await client.postUrl(url);
    req.headers.contentType = ContentType.json;
    req.write(body);
    await (await req.close().timeout(const Duration(seconds: 10))).drain<void>();
  } finally {
    client.close();
  }
}
