import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'domain/core/config.dart';
import 'ui/home/widgets/home_screen.dart';

void main() {
  runApp(const ProviderScope(child: ZineMakerApp()));
}

class ZineMakerApp extends StatelessWidget {
  const ZineMakerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: app.name,
      home: const HomeScreen(),
    );
  }
}
