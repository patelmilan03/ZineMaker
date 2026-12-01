import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/services/app_services.dart';
import 'domain/core/config.dart';
import 'ui/core/app_providers.dart';
import 'ui/core/theme.dart';
import 'ui/home/widgets/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.open();
  runApp(ProviderScope(
    overrides: [appServicesProvider.overrideWithValue(services)],
    child: const ZineMakerApp(),
  ));
}

class ZineMakerApp extends StatelessWidget {
  const ZineMakerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: app.name,
        debugShowCheckedModeBanner: false,
        theme: zmTheme(),
        home: const HomeScreen(),
      );
}
