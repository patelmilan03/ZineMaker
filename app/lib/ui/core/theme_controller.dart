// Saving and applying the look and the day or night choice. Both are kept in
// the device's own meta table, so they survive restarts and never leave the
// phone.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/repositories/zine_repository.dart';
import 'palette.dart';
import 'theme.dart';

const themeMetaKey = 'theme';
const modeMetaKey = 'mode';

enum ZmMode {
  auto('Follow phone'),
  day('Day'),
  night('Night');

  const ZmMode(this.label);
  final String label;
}

ZmMode zmMode = ZmMode.auto;

bool _isNight() => switch (zmMode) {
      ZmMode.auto => WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
      ZmMode.day => false,
      ZmMode.night => true,
    };

/// Reads the saved look before the first frame so there is no flash of the
/// default colours.
Future<void> loadSavedTheme(ZineRepository repo) async {
  final saved = await repo.getMeta(themeMetaKey);
  final mode = await repo.getMeta(modeMetaKey);
  zmMode = ZmMode.values.asNameMap()[mode] ?? ZmMode.auto;
  Zm.use(zmPaletteById(saved is String ? saved : null), night: _isNight());
  _systemBars();
}

/// Switches the whole app to [palette] now and remembers it.
///
/// Widgets read their colours from [Zm] while building, so after the palette
/// changes every built widget is marked dirty. State and the route stack stay
/// as they are; only the colours change.
Future<void> setTheme(ZineRepository repo, ZmPalette palette) async {
  if (palette.id == Zm.palette.id) return;
  _apply(palette);
  await repo.setMeta(themeMetaKey, palette.id);
}

Future<void> setMode(ZineRepository repo, ZmMode mode) async {
  if (mode == zmMode) return;
  zmMode = mode;
  _apply(Zm.palette);
  await repo.setMeta(modeMetaKey, mode.name);
}

/// The phone switched between light and dark.
void phoneModeChanged() {
  if (zmMode == ZmMode.auto && _isNight() != Zm.night) _apply(Zm.palette);
}

void _apply(ZmPalette palette) {
  Zm.use(palette, night: _isNight());
  _systemBars();
  rebuildEverything();
}

void rebuildEverything() {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}

void _systemBars() {
  // Status icons sit on the mat, which some looks have light.
  final icons = Zm.onMat.computeLuminance() > 0.5 ? Brightness.light : Brightness.dark;
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: icons,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: icons,
    systemNavigationBarContrastEnforced: false,
  ));
}
