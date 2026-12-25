import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/posthog_setup.dart';

import '../ui/support/test_app.dart';

const _channel = MethodChannel('posthog_flutter');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <String>[];
  late TestEnv env;

  setUp(() async {
    calls.clear();
    env = await TestEnv.create();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async {
      calls.add(call.method);
      return null;
    });
  });
  tearDown(() async {
    await setUsageStatsAllowed(env.repo, false);
    postHogTokenForTest = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    await env.dispose();
  });

  Future<void> useEverything() async {
    await identifyPostHogUser('user', email: 'a@b.c');
    captureEvent('zine_created');
    appLog('a line');
    await resetPostHogUser();
    await pumpEventQueue();
  }

  test('without a token nothing reaches the PostHog plugin, even after a yes', () async {
    await setUsageStatsAllowed(env.repo, true);
    await useEverything();
    expect(usageStatsAvailable, isFalse);
    expect(calls, isEmpty);
  });

  test('it is on at the first start', () async {
    postHogTokenForTest = 'phc_test';
    await loadUsageStatsChoice(env.repo);
    await useEverything();
    expect(usageStatsAllowed.value, isTrue);
    expect(calls, containsAllInOrder(['setup', 'enable', 'capture']));
  });

  test('a saved no is kept at the next start, and nothing is sent', () async {
    postHogTokenForTest = 'phc_test';
    await env.repo.setMeta(usageStatsMetaKey, false);
    await loadUsageStatsChoice(env.repo);
    await useEverything();
    expect(usageStatsAllowed.value, isFalse);
    expect(calls, isEmpty);
  });

  test('a yes starts PostHog and is remembered, a no stops it', () async {
    postHogTokenForTest = 'phc_test';
    await setUsageStatsAllowed(env.repo, true);
    await useEverything();
    expect(calls, containsAllInOrder(['setup', 'enable', 'identify', 'capture']));
    expect(await env.repo.getMeta(usageStatsMetaKey), isTrue);

    calls.clear();
    await setUsageStatsAllowed(env.repo, false);
    expect(calls, ['reset', 'disable']);
    calls.clear();
    await useEverything();
    FlutterError.reportError(const FlutterErrorDetails(exception: 'boom', silent: true));
    await pumpEventQueue();
    expect(calls, isEmpty);
    expect(await env.repo.getMeta(usageStatsMetaKey), isFalse);
  });

  test('the saved yes is used at the next start', () async {
    postHogTokenForTest = 'phc_test';
    await env.repo.setMeta(usageStatsMetaKey, true);
    await loadUsageStatsChoice(env.repo);
    expect(calls, containsAllInOrder(['setup', 'enable']));
  });

  test('flicking the switch quickly ends switched off', () async {
    postHogTokenForTest = 'phc_test';
    final on = setUsageStatsAllowed(env.repo, true);
    final off = setUsageStatsAllowed(env.repo, false);
    await Future.wait([on, off]);
    expect(calls, anyOf(isEmpty, containsAllInOrder(['enable', 'disable'])));
    expect(await env.repo.getMeta(usageStatsMetaKey), isFalse);
  });
}
