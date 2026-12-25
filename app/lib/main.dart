import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import 'data/services/app_services.dart';
import 'data/services/posthog_setup.dart';
import 'domain/core/config.dart';
import 'platform/monitoring/monitoring.dart';
import 'ui/core/app_providers.dart';
import 'ui/core/theme.dart';
import 'ui/core/theme_controller.dart';
import 'ui/home/widgets/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.open();
  await loadSavedTheme(services.repo);
  await runWithMonitoring(() async {
    // Inside, so PostHog's error handler sits on top of Sentry's: switching
    // usage statistics off then puts Sentry's back.
    await loadUsageStatsChoice(services.repo);
    runApp(ProviderScope(
      overrides: [appServicesProvider.overrideWithValue(services)],
      child: const ZineMakerApp(),
    ));
  });
}

class ZineMakerApp extends StatefulWidget {
  const ZineMakerApp({super.key});

  @override
  State<ZineMakerApp> createState() => _ZineMakerAppState();
}

class _ZineMakerAppState extends State<ZineMakerApp> with WidgetsBindingObserver {
  late final _screens = PosthogObserver();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangePlatformBrightness() => phoneModeChanged();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Zm.listenable, usageStatsAllowed]),
        builder: (context, _) => MaterialApp(
          title: app.name,
          debugShowCheckedModeBanner: false,
          theme: zmTheme(),
          navigatorObservers: [if (usageStatsOn) _screens],
          home: const HomeScreen(),
        ),
      );
}
