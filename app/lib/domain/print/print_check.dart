// Things worth a look before printing: photos that will print soft, pages
// that are still empty and words that don't fit.

import '../core/imposition.dart' show pageSize;
import '../core/items.dart';
import '../core/layout.dart';
import '../core/model.dart';

enum PrintIssueKind { soft, empty, long }

class PrintIssue {
  const PrintIssue(this.kind, this.page, this.lastPage);

  final PrintIssueKind kind;

  /// First page it is about, and the last one: empty pages in a row are one line.
  final int page;
  final int lastPage;
}

typedef SizeOf = ({double w, double h})? Function(String imageId);

/// [fits] says whether a page's own words fit (render.dart lays them out).
List<PrintIssue> checkZine(Zine zine, {required SizeOf sizeOf, required bool Function(int page) fits}) {
  final size = pageSize(zine.format, zine.paper);
  final W = size.widthMm, H = size.heightMm;

  bool soft(Box? slot, Photo? photo) {
    final src = photo == null ? null : sizeOf(photo.imageId);
    if (slot == null || photo == null || src == null) return false;
    return dpiStatus(resolvePhoto(slot, photo, src.w, src.h).dpi) == DpiStatus.low;
  }

  final issues = <PrintIssue>[];
  for (var p = 1; p <= zine.pageCount; p++) {
    final page = zine.pages[p - 1];
    final role = pageRole(zine, p);
    final slot = boxesOf(zine, p).photo;
    if (soft(slot, page.photo) || page.items.any((it) => !it.parked && soft(contentBox(it, W, H), it.photo))) {
      issues.add(PrintIssue(PrintIssueKind.soft, p, p));
    }
    // A blank back cover, or a page set to Blank, is a choice.
    final onPurpose = (role == PageRole.back && page.backMode == BackMode.blank) || (role == PageRole.text && page.textMode == TextMode.blank);
    final empty = role == PageRole.cover ? page.photo == null && page.items.isEmpty && page.stickers.isEmpty && page.drawing.isEmpty : !pageHasContent(zine, p) && !onPurpose;
    if (empty) {
      final before = issues.lastOrNull;
      if (before != null && before.kind == PrintIssueKind.empty && before.page > 1 && before.lastPage == p - 1 && p < zine.pageCount) {
        issues.last = PrintIssue(PrintIssueKind.empty, before.page, p);
      } else {
        issues.add(PrintIssue(PrintIssueKind.empty, p, p));
      }
    }
    if (!fits(p)) issues.add(PrintIssue(PrintIssueKind.long, p, p));
  }
  return issues;
}
