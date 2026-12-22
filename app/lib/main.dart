import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/services/app_services.dart';
import 'domain/core/config.dart';
import 'ui/core/app_providers.dart';
import 'ui/core/theme.dart';
import 'ui/core/theme_controller.dart';
import 'ui/home/widgets/home_screen.dart';
import 'ui/tour/tour.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.open();
  await loadSavedTheme(services.repo);
  runApp(ProviderScope(
    overrides: [appServicesProvider.overrideWithValue(services)],
    child: const ZineMakerApp(),
  ));
}

class ZineMakerApp extends StatelessWidget {
  const ZineMakerApp({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Zm.listenable,
        builder: (context, palette, _) => MaterialApp(
          title: app.name,
          debugShowCheckedModeBanner: false,
          theme: zmTheme(),
          navigatorKey: Tour.instance.navigator,
          navigatorObservers: [Tour.instance.observer],
          builder: (context, child) => TourOverlay(child: child!),
          home: const HomeScreen(),
        ),
      );
}
