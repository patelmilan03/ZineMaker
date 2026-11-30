// Photos as files in the app's private folder (D5-T1): the untouched
// original and the 1600 px editing preview, plus a row in [Photos].

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../domain/core/model.dart' show uid;
import '../../platform/images/images.dart';
import '../db/app_database.dart';

class FileImageStore implements ImageStore {
  FileImageStore(this._db, Directory root) : _dir = Directory(p.join(root.path, 'photos'));

  final AppDatabase _db;
  final Directory _dir;

  File _original(String id) => File(p.join(_dir.path, '$id.orig'));
  File _preview(String id) => File(p.join(_dir.path, '$id.preview.jpg'));

  @override
  Future<ImageRecord?> getImage(String id) async {
    final row = await infoOf(id);
    if (row == null) return null;
    try {
      return ImageRecord(
        id: row.id,
        zineId: row.zineId,
        bytes: await _original(id).readAsBytes(),
        preview: await _preview(id).readAsBytes(),
        w: row.w,
        h: row.h,
        pw: row.pw,
        ph: row.ph,
        createdAt: row.createdAt,
      );
    } on FileSystemException {
      return null;
    }
  }

  /// Size and owner only, without reading the files.
  Future<PhotoRow?> infoOf(String id) =>
      (_db.select(_db.photos)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<Uint8List?> previewBytes(String id) async {
    try {
      return await _preview(id).readAsBytes();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> putImage(ImageRecord rec) async {
    await _dir.create(recursive: true);
    await _original(rec.id).writeAsBytes(rec.bytes, flush: true);
    await _preview(rec.id).writeAsBytes(rec.preview, flush: true);
    await _db.into(_db.photos).insertOnConflictUpdate(PhotosCompanion.insert(
          id: rec.id,
          zineId: rec.zineId,
          w: rec.w,
          h: rec.h,
          pw: rec.pw,
          ph: rec.ph,
          createdAt: rec.createdAt,
        ));
  }

  @override
  Future<void> deleteImage(String id) async {
    await (_db.delete(_db.photos)..where((t) => t.id.equals(id))).go();
    for (final f in [_original(id), _preview(id)]) {
      if (await f.exists()) await f.delete();
    }
  }

  Future<List<String>> idsForZine(String zineId) async {
    final rows = await (_db.select(_db.photos)..where((t) => t.zineId.equals(zineId))).get();
    return [for (final r in rows) r.id];
  }

  /// Deletes the zine's photos that are not in [keep] (when the editor
  /// closes, once undo can no longer bring them back).
  Future<void> deleteUnused(String zineId, Set<String> keep) async {
    for (final id in await idsForZine(zineId)) {
      if (!keep.contains(id)) await deleteImage(id);
    }
  }

  /// A copy of photo [id] owned by [zineId] (Duplicate). Returns the new id.
  Future<String?> copyImage(String id, String zineId) async {
    final row = await infoOf(id);
    if (row == null) return null;
    final newId = uid('i');
    await _dir.create(recursive: true);
    await _original(id).copy(_original(newId).path);
    await _preview(id).copy(_preview(newId).path);
    await _db.into(_db.photos).insert(
          row.copyWith(id: newId, zineId: zineId, createdAt: DateTime.now().millisecondsSinceEpoch),
        );
    return newId;
  }
}
