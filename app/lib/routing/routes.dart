// Navigation between screens. Home is the root; the other screens stack on
// top, so Android's back gesture works everywhere.

import 'package:flutter/material.dart';

import '../ui/editor/widgets/editor_screen.dart';
import '../ui/editor/widgets/pages_screen.dart';
import '../ui/export/widgets/export_screen.dart';
import '../ui/export/widgets/pictures_screen.dart';
import '../ui/export/widgets/print_check_screen.dart';
import '../ui/export/widgets/video_screen.dart';
import '../ui/fold/widgets/fold_screen.dart';
import '../ui/fold/widgets/folded_screen.dart';
import '../ui/home/widgets/search_screen.dart';
import '../ui/look/widgets/look_screen.dart';
import '../ui/new_zine/widgets/details_screen.dart';
import '../ui/new_zine/widgets/draft_screen.dart';
import '../ui/new_zine/widgets/new_zine_screen.dart';
import '../ui/new_zine/widgets/starter_screen.dart';
import '../ui/preview/widgets/preview_screen.dart';
import '../data/services/starters.dart' show Starter;
import '../ui/editor/view_models/editor_controller.dart';

enum From { home, editor, preview }

Route<T> _route<T>(Widget page, String name) => MaterialPageRoute<T>(builder: (_) => page, settings: RouteSettings(name: name));

Future<T?> _push<T>(BuildContext context, Widget page, String name) => Navigator.of(context).push(_route<T>(page, name));

Future<void> openNew(BuildContext context) => _push(context, const NewZineScreen(), '/new');

Future<void> openStarter(BuildContext context, Starter starter) => _push(context, StarterScreen(starter: starter), '/starter');

Future<void> openDetails(BuildContext context, {Starter? starter}) => _push(context, DetailsScreen(starter: starter), '/details');

/// A draft from [photos] just picked.
Future<void> openDraft(BuildContext context, DraftPhotos photos) => _push(context, DraftScreen(photos: photos), '/draft');

/// Opens the editor. [fresh] is a zine just made: back goes to the mat, not to
/// the screens that made it.
Future<void> openEditor(BuildContext context, String id, {int page = 1, EditorTab? tab, bool replace = false, bool fresh = false}) {
  final nav = Navigator.of(context);
  final r = _route<void>(EditorScreen(zineId: id, initialPage: page, initialTab: tab), '/editor');
  if (fresh) return nav.pushAndRemoveUntil(r, (route) => route.isFirst);
  return replace ? nav.pushReplacement(r) : nav.push(r);
}

/// All pages in a grid, to change their order.
Future<void> openPages(BuildContext context, EditorController controller) => _push(context, PagesScreen(controller: controller), '/pages');

Future<void> openPreview(BuildContext context, String id, {From from = From.home, int page = 1}) =>
    _push(context, PreviewScreen(zineId: id, from: from, page: page), '/preview');

Future<void> openPrintCheck(BuildContext context, String id) => _push(context, PrintCheckScreen(zineId: id), '/check');

Future<void> openExport(BuildContext context, String id, {bool replace = false}) {
  final r = _route<void>(ExportScreen(zineId: id), '/export');
  return replace ? Navigator.of(context).pushReplacement(r) : Navigator.of(context).push(r);
}

Future<void> openPictures(BuildContext context, String id) => _push(context, PicturesScreen(zineId: id), '/pictures');

Future<void> openVideo(BuildContext context, String id) => _push(context, VideoScreen(zineId: id), '/video');

/// The fold guide for a zine, or for practice without one. True when the last
/// step was reached.
Future<bool> openFold(BuildContext context, [String? id]) async => await _push<bool>(context, FoldScreen(zineId: id), '/fold') ?? false;

Future<void> openFolded(BuildContext context, String id) => _push(context, FoldedScreen(zineId: id), '/folded');

Future<void> openLook(BuildContext context) => _push(context, const LookScreen(), '/look');

/// Search over the mat; finishes with the id of the zine picked.
Future<String?> openSearch(BuildContext context) => _push<String>(context, const SearchScreen(), '/search');
