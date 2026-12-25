import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

import 'data/services/app_services.dart';
import 'data/services/posthog_setup.dart';
import 'domain/core/config.dart';
import 'ui/core/app_providers.dart';
import 'ui/core/theme.dart';
import 'ui/core/theme_controller.dart';
import 'ui/home/widgets/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await setupPostHog();
  final services = await AppServices.open();
  await loadSavedTheme(services.repo);
  runApp(ProviderScope(
    overrides: [appServicesProvider.overrideWithValue(services)],
    child: const ZineMakerApp(),
  ));
}

class ZineMakerApp extends StatefulWidget {
  const ZineMakerApp({super.key});

  @override
  State<ZineMakerApp> createState() => _ZineMakerAppState();
}

class _ZineMakerAppState extends State<ZineMakerApp> with WidgetsBindingObserver {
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
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Zm.listenable,
        builder: (context, _, _) => MaterialApp(
          title: app.name,
          debugShowCheckedModeBanner: false,
          theme: zmTheme(),
          navigatorObservers: [if (PosthogEnv.projectToken.trim().isNotEmpty) PosthogObserver()],
          home: const HomeScreen(),
        ),
      );
}
