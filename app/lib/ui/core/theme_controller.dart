// Saving and applying the colour theme. The id is kept in the device's own
// meta table (key 'theme'), so it survives restarts and never leaves the phone.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/zine_repository.dart';
import 'palette.dart';
import 'theme.dart';

const themeMetaKey = 'theme';

/// Reads the saved theme before the first frame so there is no flash of the
/// default colours.
Future<void> loadSavedTheme(ZineRepository repo) async {
  final saved = await repo.getMeta(themeMetaKey);
  final palette = zmPaletteById(saved is String ? saved : null);
  Zm.use(palette);
  _systemBars(palette);
}

/// Switches the whole app to [palette] now and remembers it.
///
/// Widgets read their colours from [Zm] while building, so after the palette
/// changes every built widget is marked dirty. State and the route stack stay
/// as they are; only the colours change.
Future<void> setTheme(ZineRepository repo, ZmPalette palette) async {
  if (palette.id == Zm.palette.id) return;
  Zm.use(palette);
  _systemBars(palette);
  rebuildEverything();
  await repo.setMeta(themeMetaKey, palette.id);
}

void rebuildEverything() {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}

void _systemBars(ZmPalette p) {
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
    systemNavigationBarColor: p.paper,
    systemNavigationBarIconBrightness: p.dark ? Brightness.light : Brightness.dark,
  ));
}
