// Undo that outlives a visit to the editor: the last few zines keep their
// history until the app closes. A photo that only the history still shows is
// deleted when that history goes.

import 'dart:convert';

import '../../../data/repositories/image_files.dart';
import '../../../domain/core/model.dart';
import '../../../domain/editing/history.dart';

typedef KeptEdits = ({EditHistory<Zine> history, Set<String> photos});

class EditMemory {
  EditMemory(this._images, {this.limit = 5});

  final FileImageStore _images;
  final int limit;

  // Oldest first.
  final _kept = <String, KeptEdits>{};

  /// The history of [zine], if it still ends at the zine as it is now. One
  /// renamed or changed elsewhere starts again.
  KeptEdits? take(Zine zine) {
    final kept = _kept.remove(zine.id);
    if (kept == null) return null;
    final last = kept.history.value;
    if (identical(last, zine) || jsonEncode(last.toJson()) == jsonEncode(zine.toJson())) return kept;
    _tidy(kept.photos, zine);
    return null;
  }

  /// Keeps a finished visit. [photos] are all the photos it ever showed.
  Future<void> keep(EditHistory<Zine> history, Set<String> photos) async {
    final zine = history.value;
    final before = _kept.remove(zine.id);
    _kept[zine.id] = (history: history, photos: {...photos, ...?before?.photos});
    while (_kept.length > limit) {
      final oldest = _kept.remove(_kept.keys.first)!;
      await _tidy(oldest.photos, oldest.history.value);
    }
  }

  Future<void> _tidy(Set<String> photos, Zine zine) async {
    final used = imageIdsOf(zine).toSet();
    for (final id in photos) {
      if (!used.contains(id)) await _images.deleteImage(id);
    }
  }
}
