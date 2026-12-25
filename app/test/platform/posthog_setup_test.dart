import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/services/posthog_setup.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('without a token nothing reaches the PostHog plugin', () async {
    // The plugin does not exist in tests, so any call to it would throw.
    await setupPostHog(projectToken: ' ');
    await identifyPostHogUser('user', email: 'a@b.c');
    captureEvent('zine_created');
    appLog('app started');
    await resetPostHogUser();
  });
}
