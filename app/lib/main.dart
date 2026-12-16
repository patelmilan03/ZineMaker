import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import 'data/services/app_services.dart';
import 'domain/core/config.dart';
import 'ui/core/app_providers.dart';
import 'ui/core/theme.dart';
import 'ui/home/widgets/home_screen.dart';
import 'ui/tour/tour.dart';

/// Crash reporting is off unless a DSN is passed at build time
/// (`--dart-define=SENTRY_DSN=...`). It sends error type, message, stack trace
/// and app version only: no photos, no zine text, no breadcrumbs, no screenshots.
const _sentryDsn = String.fromEnvironment('SENTRY_DSN');
const _appVersion = String.fromEnvironment('APP_VERSION');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.open();
  final root = ProviderScope(
    overrides: [appServicesProvider.overrideWithValue(services)],
    child: const ZineMakerApp(),
  );
  if (_sentryDsn.isEmpty) {
    runApp(root);
    return;
  }
  await SentryFlutter.init(
    (options) {
      options.dsn = _sentryDsn;
      if (_appVersion.isNotEmpty) options.release = 'zinemaker@$_appVersion';
      options.sendDefaultPii = false;
      options.tracesSampleRate = 0;
      options.maxBreadcrumbs = 0;
      options.attachScreenshot = false;
      options.attachViewHierarchy = false;
    },
    appRunner: () => runApp(root),
  );
}

class ZineMakerApp extends StatelessWidget {
  const ZineMakerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: app.name,
        debugShowCheckedModeBanner: false,
        theme: zmTheme(),
        navigatorKey: Tour.instance.navigator,
        navigatorObservers: [Tour.instance.observer],
        builder: (context, child) => TourOverlay(child: child!),
        home: const HomeScreen(),
      );
}
