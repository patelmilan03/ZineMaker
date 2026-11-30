import 'dart:ffi';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:sqlite3/open.dart';
import 'package:zinemaker/data/db/app_database.dart';

/// Host tests use the system's SQLite: Windows ships winsqlite3.dll, CI's
/// Ubuntu has libsqlite3 (the app itself bundles SQLite on Android).
void useHostSqlite() {
  open.overrideFor(OperatingSystem.windows, () => DynamicLibrary.open('winsqlite3.dll'));
  open.overrideFor(OperatingSystem.linux, () {
    for (final name in ['libsqlite3.so', 'libsqlite3.so.0']) {
      try {
        return DynamicLibrary.open(name);
      } catch (_) {}
    }
    throw StateError('No libsqlite3 found');
  });
}

AppDatabase memoryDatabase() {
  useHostSqlite();
  return AppDatabase(NativeDatabase.memory());
}

Future<Directory> tempDir() => Directory.systemTemp.createTemp('zm_test_');
