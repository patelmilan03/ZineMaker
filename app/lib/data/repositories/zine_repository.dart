// Zines in the Drift database, stored as the model's JSON (the same JSON the
// web app keeps in IndexedDB and the backups will carry).

import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/core/model.dart';
import '../db/app_database.dart';
import 'image_files.dart';

class ZineRepository {
  ZineRepository(this._db, this.images);

  final AppDatabase _db;
  final FileImageStore images;

  /// Every zine, oldest first (the library's order).
  Future<List<Zine>> all() async {
    final rows = await (_db.select(_db.zines)..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
    return [for (final r in rows) _decode(r)];
  }

  Future<Zine?> get(String id) async {
    final row = await _row(id);
    return row == null ? null : _decode(row);
  }

  Future<int?> revisionOf(String id) async => (await _row(id))?.revision;

  Future<ZineRow?> _row(String id) => (_db.select(_db.zines)..where((t) => t.id.equals(id))).getSingleOrNull();

  Future<void> put(Zine zine) => _db.transaction(() async {
        final old = await revisionOf(zine.id);
        await _db.into(_db.zines).insertOnConflictUpdate(ZinesCompanion.insert(
              id: zine.id,
              json: jsonEncode(zine.toJson()),
              formatVersion: zineFormatVersion,
              name: zine.name,
              createdAt: zine.createdAt,
              updatedAt: zine.updatedAt,
              sample: Value(zine.sample ?? false),
              revision: Value((old ?? 0) + 1),
            ));
      });

  /// Removes the zine and its photos from this device.
  Future<void> delete(String id) async {
    await (_db.delete(_db.zines)..where((t) => t.id.equals(id))).go();
    for (final img in await images.idsForZine(id)) {
      await images.deleteImage(img);
    }
  }

  Future<Object?> getMeta(String key) async {
    final row = await (_db.select(_db.meta)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.value);
  }

  Future<void> setMeta(String key, Object? value) =>
      _db.into(_db.meta).insertOnConflictUpdate(MetaCompanion.insert(key: key, value: jsonEncode(value)));

  // formatVersion 1 is the demo's model; later versions upgrade here.
  Zine _decode(ZineRow row) => Zine.fromJson((jsonDecode(row.json) as Map).cast<String, dynamic>());
}
