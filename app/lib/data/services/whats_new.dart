// "What's new": told once to people who already used the app, and always in the
// menu. A first install counts as up to date. The website has its own list
// (web/src/app/whatsnew.ts), because the two get different things.
//
// To announce something, add a release at the top with a new id. Leave it out
// when the change is not worth interrupting someone for.

import '../repositories/zine_repository.dart';

typedef NewsItem = ({String icon, String title, String text});

/// [id] never changes once it is released: it is what a phone remembers.
typedef Release = ({String id, String date, List<NewsItem> items});

/// Newest first.
const List<Release> releases = [
  (
    id: '2026-12-mat',
    date: 'December 2026',
    items: [
      (icon: 'drop', title: 'A new look', text: 'Your zines now lie on a cutting mat. Choose from nine looks, day or night, under Look in the menu.'),
      (icon: 'imagePlus', title: 'A zine from your photos', text: 'Pick up to 8 photos and get a finished draft to change as you like.'),
      (icon: 'book', title: 'Pages that bend', text: 'In the preview, a page turns under your finger and stays where you hold it.'),
      (icon: 'print', title: 'Print or share', text: 'Print from the app, share the file, or save your pages as pictures.'),
      (icon: 'text', title: 'Cover titles you can read', text: 'Put the title on a label, or let it turn black or white to suit the photo.'),
      (icon: 'fold', title: 'A clearer fold guide', text: 'One fold at a time, with your own pages on the sheet.'),
    ],
  ),
];

const whatsNewMetaKey = 'whatsNewSeen';

/// The releases someone has not been told about. [seen] is the newest id they
/// were shown; without one, or with one no longer listed, only the latest.
List<Release> unseenReleases(Object? seen, [List<Release> all = releases]) {
  final i = all.indexWhere((r) => r.id == seen);
  return all.sublist(0, i < 0 ? 1 : i);
}

/// What to tell now, remembered as told. Nothing on a [firstRun].
Future<List<Release>> takeNews(ZineRepository repo, {required bool firstRun}) async {
  final unseen = unseenReleases(await repo.getMeta(whatsNewMetaKey));
  if (unseen.isNotEmpty) await repo.setMeta(whatsNewMetaKey, releases.first.id);
  return firstRun ? const [] : unseen;
}
