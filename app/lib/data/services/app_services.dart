// Everything the screens need from storage and the platform, created once at
// start-up (main.dart) and handed to Riverpod. Tests build one over an
// in-memory database and a temp folder.

import 'dart:io';

import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../platform/auth/supabase_gateway.dart';
import '../../platform/images/images.dart';
import '../../platform/images/photo_import.dart';
import '../../platform/images/preview_cache.dart';
import '../../platform/jpeg/jpeg_encoder.dart';
import '../../platform/pdf/pdf_builder.dart';
import '../../platform/video/video_encoder.dart';
import '../db/app_database.dart';
import '../repositories/image_files.dart';
import '../repositories/zine_repository.dart';
import '../../ui/editor/view_models/edit_memory.dart';
import 'account_service.dart';
import 'hands_free.dart';
import 'pdf_saver.dart';
import 'pro_service.dart';
import 'starters.dart';

class AppServices {
  AppServices({
    required this.db,
    required this.repo,
    required this.importer,
    required this.saver,
    required this.encoder,
    this.video = const AndroidVideoEncoder(),
    HandsFree? hands,
    ProService? pro,
    AccountService? account,
  })  : hands = hands ?? AndroidHandsFree(),
        pro = pro ?? ProService(repo),
        account = account ?? AccountService(repo, pro ?? ProService(repo), gateway: openSupabaseGateway),
        previews = PreviewCache((id) async {
          if (id.startsWith(artPrefix)) return PreviewData(await artBytes(id), w: artWidth, h: artHeight, pw: artWidth, ph: artHeight);
          final info = await repo.images.infoOf(id);
          final bytes = info == null ? null : await repo.images.previewBytes(id);
          if (info == null || bytes == null) return null;
          return PreviewData(bytes, w: info.w, h: info.h, pw: info.pw, ph: info.ph);
        });

  final AppDatabase db;

  /// Undo of the zines edited since the app opened.
  late final editMemory = EditMemory(images);
  final ZineRepository repo;
  final PhotoImporter importer;
  final PdfSaver saver;
  final JpegEncoder encoder;
  final VideoEncoder video;
  final HandsFree hands;
  final PreviewCache previews;
  final ProService pro;
  final AccountService account;

  FileImageStore get images => repo.images;

  PdfBuilder pdfBuilder() => PdfBuilder(images: PrintImages(images), encoder: encoder);

  /// The app's storage in its private folder on the device.
  static Future<AppServices> open() async {
    final dir = await getApplicationSupportDirectory();
    final db = AppDatabase(NativeDatabase.createInBackground(File(p.join(dir.path, 'zinemaker.sqlite'))));
    const encoder = AndroidJpegEncoder();
    return AppServices(
      db: db,
      repo: ZineRepository(db, FileImageStore(db, dir)),
      importer: PhotoImporter(encoder: encoder),
      saver: const AndroidPdfSaver(),
      encoder: encoder,
    );
  }
}
