import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import '../repositories/zine_repository.dart';

// Lets callers pass a severity to appLog() without importing the SDK.
export 'package:posthog_flutter/posthog_flutter.dart' show PostHogLogSeverity;

/// PostHog credentials embedded at build time via --dart-define (or
/// --dart-define-from-file=.env), see .env.example:
///
/// ```bash
/// flutter run --dart-define-from-file=.env
/// ```
class PosthogEnv {
  static const projectToken = String.fromEnvironment('POSTHOG_PROJECT_TOKEN');
  static const host = String.fromEnvironment(
    'POSTHOG_HOST',
    defaultValue: 'https://us.i.posthog.com',
  );
}

const usageStatsMetaKey = 'usageStats';

/// Stands in for the build's token in tests.
@visibleForTesting
String? postHogTokenForTest;
String get _token => (postHogTokenForTest ?? PosthogEnv.projectToken).trim();

/// Whether this build can send usage statistics at all. The switch only shows
/// when it can.
bool get usageStatsAvailable => _token.isNotEmpty;

/// The person's own choice: on unless they turned it off (the switch under
/// Privacy). False only until the saved choice is read at start-up. While it is
/// off PostHog is not even started, so nothing is sent, error reports included.
final ValueNotifier<bool> usageStatsAllowed = ValueNotifier(false);

bool get usageStatsOn => usageStatsAllowed.value && usageStatsAvailable;

bool _started = false;
Future<void> _pending = Future.value();

/// Brings PostHog in line with the current choice. Runs one at a time, so
/// flicking the switch quickly always ends on the last choice.
Future<void> _follow() => _pending = _pending.then((_) async {
      if (usageStatsOn == _started) return;
      _started = usageStatsOn;
      if (_started) return setupPostHog(projectToken: _token);
      // Dropping the random id first: a reset can clear the saved opt-out.
      for (final step in [Posthog().reset, Posthog().optOut]) {
        try {
          await step();
        } catch (error) {
          if (kDebugMode) developer.log('PostHog opt-out failed: $error', name: 'PostHog', level: 1000);
        }
      }
    });

/// Reads the saved choice at start-up and starts PostHog unless it is a no.
Future<void> loadUsageStatsChoice(ZineRepository repo) async {
  usageStatsAllowed.value = await repo.getMeta(usageStatsMetaKey) != false;
  await _follow();
}

/// The switch was turned on or off.
Future<void> setUsageStatsAllowed(ZineRepository repo, bool allowed) async {
  usageStatsAllowed.value = allowed;
  await Future.wait([repo.setMeta(usageStatsMetaKey, allowed), _follow()]);
}

/// Sets up the PostHog Flutter SDK manually from Dart when configured.
///
/// Native auto-init is disabled with `com.posthog.posthog.AUTO_INIT: false`
/// in android/app/src/main/AndroidManifest.xml. Call sites reach the client
/// through the `Posthog()` singleton from `package:posthog_flutter`.
///
/// A missing token never breaks the app: setup is skipped (and an error is
/// logged in debug builds).
///
/// The [projectToken] and [host] parameters allow tests to pass values
/// directly, while production builds read from [PosthogEnv].
Future<void> setupPostHog({
  String projectToken = PosthogEnv.projectToken,
  String host = PosthogEnv.host,
}) async {
  final trimmedToken = projectToken.trim();
  if (trimmedToken.isEmpty) {
    if (kDebugMode) {
      developer.log(
        'POSTHOG_PROJECT_TOKEN variable required by PostHog is missing or un-configured, this causes events to be silently missed. This error stops appearing once POSTHOG_PROJECT_TOKEN is configured',
        name: 'PostHog',
        level: 1000,
      );
    }
    return;
  }

  final trimmedHost =
      host.trim().isEmpty ? 'https://us.i.posthog.com' : host.trim();
  final config = PostHogConfig(trimmedToken);
  config.host = trimmedHost;
  config.debug = kDebugMode;

  // Capture uncaught Flutter framework and platform dispatcher errors. These
  // are sent unfiltered: a message can quote zine words or a photo's path, and
  // the privacy page must say so.
  config.errorTrackingConfig.captureFlutterErrors = true;
  config.errorTrackingConfig.capturePlatformDispatcherErrors = true;
  config.errorTrackingConfig.inAppIncludes.add('package:zinemaker');

  // No location worked out from the IP address.
  config.disableGeoIp = true;

  // PostHog Logs: only lines emitted through appLog() below are exported.
  config.logsConfig.serviceName = 'zinemaker';
  config.logsConfig.environment = kDebugMode ? 'development' : 'production';

  try {
    await Posthog().setup(config);
    await Posthog().optIn(); // the SDK remembers an earlier opt-out
    appLog('app started');
  } catch (error) {
    // Analytics must never stop the app from starting.
    if (kDebugMode) {
      developer.log('PostHog setup failed: $error', name: 'PostHog', level: 1000);
    }
  }
}

/// Ties everything captured on this device (events and errors) to the signed-in
/// account. [userId] is the account's stable Supabase user id; the email is a
/// person property, never the distinct id. Call once after sign-in succeeds.
/// Never throws and does nothing when PostHog is not configured.
Future<void> identifyPostHogUser(String userId, {String? email}) async {
  if (userId.isEmpty || !usageStatsOn) return;
  try {
    await Posthog().identify(
      userId: userId,
      userProperties: {
        if (email != null && email.isNotEmpty) 'email': email,
      },
    );
  } catch (error) {
    if (kDebugMode) {
      developer.log('PostHog identify failed: $error', name: 'PostHog', level: 900);
    }
  }
}

/// Records a product event for whoever is using the app (attributed to the
/// signed-in account once identified, anonymous before). Never throws and does
/// nothing when PostHog is not configured. Keep PII out of [properties].
void captureEvent(String event, [Map<String, Object>? properties]) {
  if (!usageStatsOn) return;
  Posthog().capture(eventName: event, properties: properties).catchError((Object error) {
    if (kDebugMode) {
      developer.log('PostHog capture failed: $error', name: 'PostHog', level: 900);
    }
  });
}

/// Emits a structured log line to PostHog Logs. This is the only path into the
/// exporter: the app's other logging (print, debugPrint, dart:developer) is not
/// exported. Never throws, never waits on delivery (the SDK batches and flushes
/// in the background) and does nothing when PostHog is not configured. Keep
/// secrets and user data out of [body] and [attributes].
void appLog(
  String body, {
  PostHogLogSeverity level = PostHogLogSeverity.info,
  Map<String, Object>? attributes,
}) {
  if (!usageStatsOn) return;
  try {
    Posthog().captureLog(body: body, level: level, attributes: attributes);
  } catch (error) {
    if (kDebugMode) {
      developer.log('PostHog log failed: $error', name: 'PostHog', level: 900);
    }
  }
}

/// Starts a fresh anonymous identity after sign-out. Never throws.
Future<void> resetPostHogUser() async {
  if (!usageStatsOn) return;
  try {
    await Posthog().reset();
  } catch (error) {
    if (kDebugMode) {
      developer.log('PostHog reset failed: $error', name: 'PostHog', level: 900);
    }
  }
}
