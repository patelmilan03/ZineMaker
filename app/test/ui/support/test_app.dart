import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/data/services/account_service.dart';
import 'package:zinemaker/data/services/app_services.dart';
import 'package:zinemaker/data/services/pdf_saver.dart';
import 'package:zinemaker/data/services/whats_new.dart';
import 'package:zinemaker/main.dart';
import 'package:zinemaker/platform/images/photo_import.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';
import 'package:zinemaker/ui/core/app_providers.dart';
import 'package:zinemaker/ui/core/tips.dart';

import '../../data/support/host_sqlite.dart';

/// Remembers what the app asked to save instead of opening Android's picker.
class FakeSaver implements PdfSaver {
  final saved = <(String, Uint8List)>[];

  @override
  Future<SaveResult> save(Uint8List bytes, String fileName) async {
    saved.add((fileName, bytes));
    return SaveResult(SaveOutcome.saved, location: 'content://test/$fileName');
  }

  final shared = <List<NamedFile>>[];
  final printed = <({String name, String paper, bool twoSided, Uint8List bytes})>[];
  final pictures = <List<NamedFile>>[];

  @override
  Future<SaveResult> share(List<NamedFile> files) async {
    shared.add(files);
    return const SaveResult(SaveOutcome.saved);
  }

  @override
  Future<SaveResult> printPdf(Uint8List bytes, String fileName, {required String paper, required bool twoSided}) async {
    printed.add((name: fileName, paper: paper, twoSided: twoSided, bytes: bytes));
    return const SaveResult(SaveOutcome.saved);
  }

  @override
  Future<SaveResult> savePictures(List<NamedFile> files) async {
    pictures.add(files);
    return const SaveResult(SaveOutcome.saved);
  }
}

class TestEnv {
  TestEnv._(this.services, this.dir, this.saver);

  final AppServices services;
  final Directory dir;
  final FakeSaver saver;

  ZineRepository get repo => services.repo;

  /// Storage in memory and a temp folder. [seeded] skips the sample zines
  /// (they take a while to draw), unless a test wants them.
  /// [tips] shows the one-time tips; they would cover the screens under test.
  /// [news] does the same for What's new.
  static Future<TestEnv> create({bool seeded = true, bool tips = false, bool news = false, AccountService Function(ZineRepository)? account}) async {
    final db = memoryDatabase();
    final dir = await tempDir();
    const encoder = DartJpegEncoder();
    final saver = FakeSaver();
    final repo = ZineRepository(db, FileImageStore(db, dir));
    final services = AppServices(
      db: db,
      repo: repo,
      account: account?.call(repo),
      importer: PhotoImporter(encoder: encoder),
      saver: saver,
      encoder: encoder,
    );
    if (seeded) await services.repo.setMeta('seeded', true);
    if (!tips) await services.repo.setMeta(tipsMetaKey, [for (final t in Tip.values) t.name]);
    if (seeded && !news) await services.repo.setMeta(whatsNewMetaKey, releases.first.id);
    return TestEnv._(services, dir, saver);
  }

  Widget app() => ProviderScope(
        overrides: [appServicesProvider.overrideWithValue(services)],
        child: const ZineMakerApp(),
      );

  Future<void> dispose() async {
    await services.db.close();
    await dir.delete(recursive: true);
  }
}
