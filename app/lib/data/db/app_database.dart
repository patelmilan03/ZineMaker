// Local storage (D5-T1): Drift over SQLite. A zine is its JSON plus typed
// columns for listing and (from M8) sync state; photos are files on disk with
// one row each. Versioned migrations live here.

import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// Version of the zine JSON stored in [Zines.json]. Bump when the model
/// changes shape and add the upgrade in ZineRepository.
const zineFormatVersion = 1;

@DataClassName('ZineRow')
class Zines extends Table {
  TextColumn get id => text()();
  TextColumn get json => text()();
  IntColumn get formatVersion => integer()();
  TextColumn get name => text()();
  IntColumn get createdAt => integer()();
  IntColumn get updatedAt => integer()();
  BoolColumn get sample => boolean().withDefault(const Constant(false))();
  // Counts local saves; Drive backup (M8) compares it with the backed-up one.
  IntColumn get revision => integer().withDefault(const Constant(1))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('PhotoRow')
class Photos extends Table {
  TextColumn get id => text()();
  TextColumn get zineId => text()();
  IntColumn get w => integer()(); // original, EXIF orientation applied
  IntColumn get h => integer()();
  IntColumn get pw => integer()(); // editing preview
  IntColumn get ph => integer()();
  IntColumn get createdAt => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MetaRow')
class Meta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()(); // JSON

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Zines, Photos, Meta])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await m.createIndex(Index('photos_zine', 'CREATE INDEX photos_zine ON photos (zine_id)'));
        },
      );
}
