// Crash reporting (Sentry), off unless a DSN is passed at build time
// (`--dart-define=SENTRY_DSN=...`, set by the release workflow).
//
// Sent: error type, a cleaned message, the stack trace, app version, phone model
// and Android version. Never sent: photos, zine text, zine or file names,
// emails, an install id, screenshots. Sentry is told not to store the IP address.
// Nothing is sent when the app is just used, only on an error.
//
// The rules here and in web/src/core/monitoring.ts are the same, and the
// privacy page describes them: change all three together.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

const _dsn = String.fromEnvironment('SENTRY_DSN');
const _version = String.fromEnvironment('APP_VERSION');
const _maxMessage = 200;

/// Runs [start], with crash reporting around it when this build has a DSN.
Future<void> runWithMonitoring(FutureOr<void> Function() start) async {
  if (_dsn.isEmpty) {
    await start();
    return;
  }
  await SentryFlutter.init((o) => configureMonitoring(o, _dsn, _version), appRunner: start);
}

@visibleForTesting
void configureMonitoring(SentryFlutterOptions o, String dsn, String version) {
  o.dsn = dsn;
  if (version.isNotEmpty) o.release = 'zinemaker@$version';
  o.beforeSend = (event, hint) {
    hint.clear();
    return scrubEvent(event);
  };
  o.sendDefaultPii = false; // also tells Sentry not to store the IP address
  o.maxBreadcrumbs = 0;
  o.enablePrintBreadcrumbs = false;
  o.attachScreenshot = false;
  // ignore: experimental_member_use
  o.attachViewHierarchy = false;
  o.sendClientReports = false;
  o.enableAutoPerformanceTracing = false;
  // Sessions are sent on every start and carry an install id.
  o.enableAutoSessionTracking = false;
  // Crashes in Android's own code are sent without passing beforeSend, with an
  // install id and messages that can hold a photo's path. Dart errors only.
  o.enableNativeCrashHandling = false;
  o.anrEnabled = false;
  o.enableTombstone = false;
  o.enableAutoNativeBreadcrumbs = false;
}

/// An error message without anything a person wrote: parsers and the database
/// put the data that failed in their messages.
@visibleForTesting
String cleanMessage(String raw) {
  var s = raw;
  s = s.replaceFirstMapped(
      RegExp(r'\b(with value|parameters|causing statement):[\s\S]*$', caseSensitive: false), (m) => '${m[1]}: […]');
  // From the first opening quote to the last quote. An apostrophe inside a word is not one.
  s = s.replaceFirst(RegExp(r'''(?<![\p{L}\p{N}])["'`“‘«][\s\S]*["'`”’»]''', unicode: true), '[…]');
  s = s.replaceFirst(RegExp(r'''(?<![\p{L}\p{N}])["'`“‘«][\s\S]*$''', unicode: true), '[…]');
  s = s.split(RegExp(r'[\r\n]')).first;
  s = s.replaceAll(RegExp(r'\b(data|blob|file|content|https?):\S+', caseSensitive: false), '[link]');
  s = s.replaceAll(RegExp(r'\S+@\S+'), '[email]');
  s = s.replaceAll(RegExp(r'(?:[A-Za-z]:)?(?:[\\/][^\s\\/:]+){2,}'), '[path]');
  s = s.replaceAll(
      RegExp(r'\S+\.(jpe?g|png|gif|webp|heic|heif|avif|bmp|tiff?|svg|pdf|zip|json)\b', caseSensitive: false), '[file]');
  s = s.trim();
  return s.length > _maxMessage ? s.substring(0, _maxMessage) : s;
}

/// Rebuild the event from the fields we allow; anything else the SDK or an
/// update to it adds is dropped.
@visibleForTesting
SentryEvent scrubEvent(SentryEvent event) {
  final device = event.contexts.device;
  final os = event.contexts.operatingSystem;
  final message = event.message;
  return SentryEvent(
    eventId: event.eventId,
    timestamp: event.timestamp,
    platform: event.platform,
    release: event.release,
    dist: event.dist,
    environment: event.environment,
    level: event.level,
    sdk: event.sdk,
    debugMeta: event.debugMeta, // needed to read an obfuscated stack trace
    message: message == null ? null : SentryMessage(cleanMessage(message.formatted)),
    exceptions: [
      for (final e in event.exceptions ?? const <SentryException>[])
        SentryException(
          type: e.type,
          value: e.value == null ? null : cleanMessage(e.value!),
          module: e.module,
          stackTrace: e.stackTrace,
          mechanism: e.mechanism == null ? null : Mechanism(type: e.mechanism!.type, handled: e.mechanism!.handled),
        ),
    ],
    contexts: Contexts(
      device: device == null
          ? null
          : SentryDevice(manufacturer: device.manufacturer, brand: device.brand, model: device.model, arch: device.arch),
      operatingSystem: os == null ? null : SentryOperatingSystem(name: os.name, version: os.version),
    ),
  );
}
