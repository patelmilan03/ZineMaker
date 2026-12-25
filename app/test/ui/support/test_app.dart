import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/data/services/account_service.dart';
import 'package:zinemaker/data/services/app_services.dart';
import 'package:zinemaker/data/services/hands_free.dart';
import 'package:zinemaker/data/services/pdf_saver.dart';
import 'package:zinemaker/main.dart';
import 'package:zinemaker/platform/images/photo_import.dart';
import 'package:zinemaker/platform/jpeg/jpeg_encoder.dart';
import 'package:zinemaker/platform/video/video_encoder.dart';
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
  final gallery = <List<NamedFile>>[];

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
  Future<SaveResult> saveToGallery(List<NamedFile> files) async {
    gallery.add(files);
    return const SaveResult(SaveOutcome.saved);
  }
}

/// Counts frames instead of encoding them. [largest] is the longest side it takes.
class FakeVideo implements VideoEncoder {
  int largest = 1920;
  ({int width, int height, int fps})? size;
  int pictures = 0, frames = 0;
  bool finished = false, cancelled = false;
  Uint8List? first;

  @override
  Future<bool> start({required int width, required int height, required int fps}) async {
    if (width > largest || height > largest) return false;
    size = (width: width, height: height, fps: fps);
    pictures = frames = 0;
    finished = cancelled = false;
    return true;
  }

  @override
  Future<void> frame(Uint8List rgba, {int repeat = 1}) async {
    if (rgba.length != size!.width * size!.height * 4) throw StateError('wrong frame size');
    first ??= rgba;
    pictures++;
    frames += repeat;
  }

  @override
  Future<Uint8List> finish() async {
    finished = true;
    return Uint8List.fromList([1, 2, 3]);
  }

  @override
  Future<void> cancel() async => cancelled = !finished;
}

/// A phone that hears what the test says.
class FakeHands implements HandsFree {
  final heard = StreamController<HandsEvent>.broadcast(sync: true);
  bool canListen = true;
  VoiceStart answer = VoiceStart.listening;
  bool listening = false, volume = false, awake = false;
  int asked = 0, settingsOpened = 0;

  @override
  Stream<HandsEvent> get events => heard.stream;

  @override
  Future<bool> voiceAvailable() async => canListen;

  @override
  Future<VoiceStart> listen() async {
    asked++;
    listening = answer == VoiceStart.listening;
    return answer;
  }

  @override
  Future<void> stopListening() async => listening = false;

  @override
  Future<void> volumeKeys(bool on) async => volume = on;

  @override
  Future<void> keepAwake(bool on) async => awake = on;

  @override
  Future<void> openSettings() async => settingsOpened++;
}

class TestEnv {
  TestEnv._(this.services, this.dir, this.saver);

  final AppServices services;
  final Directory dir;
  final FakeSaver saver;
  FakeVideo get video => services.video as FakeVideo;
  FakeHands get hands => services.hands as FakeHands;

  ZineRepository get repo => services.repo;

  /// Storage in memory and a temp folder. [seeded] skips the sample zines
  /// (they take a while to draw), unless a test wants them.
  /// [tips] shows the one-time tips; they would cover the screens under test.
  static Future<TestEnv> create({bool seeded = true, bool tips = false, AccountService Function(ZineRepository)? account}) async {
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
      video: FakeVideo(),
      hands: FakeHands(),
    );
    if (seeded) await services.repo.setMeta('seeded', true);
    if (!tips) await services.repo.setMeta(tipsMetaKey, [for (final t in Tip.values) t.name]);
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
