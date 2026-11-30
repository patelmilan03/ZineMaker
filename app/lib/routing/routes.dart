// Navigation between screens (the demo's app.go). Home is the root; the
// other screens stack on top, so Android's back gesture works everywhere.

import 'package:flutter/material.dart';

import '../ui/editor/widgets/editor_screen.dart';
import '../ui/export/widgets/export_screen.dart';
import '../ui/fold/widgets/fold_tutorial_screen.dart';
import '../ui/new_zine/widgets/new_zine_screen.dart';
import '../ui/preview/widgets/preview_screen.dart';

enum From { home, editor, preview }

Route<T> _route<T>(Widget page, String name) => MaterialPageRoute<T>(builder: (_) => page, settings: RouteSettings(name: name));

Future<void> openNew(BuildContext context) => Navigator.of(context).push(_route(const NewZineScreen(), '/new'));

Future<void> openEditor(BuildContext context, String id, {int page = 1, bool replace = false}) {
  final r = _route<void>(EditorScreen(zineId: id, initialPage: page), '/editor');
  return replace ? Navigator.of(context).pushReplacement(r) : Navigator.of(context).push(r);
}

Future<void> openPreview(BuildContext context, String id, {From from = From.home, int page = 1}) =>
    Navigator.of(context).push(_route(PreviewScreen(zineId: id, from: from, page: page), '/preview'));

Future<void> openExport(BuildContext context, String id) =>
    Navigator.of(context).push(_route(ExportScreen(zineId: id), '/export'));

Future<void> openFoldTutorial(BuildContext context, String id) =>
    Navigator.of(context).push(_route(FoldTutorialScreen(zineId: id), '/fold'));
