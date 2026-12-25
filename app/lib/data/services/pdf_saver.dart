// Handing a finished file to Android: the "Save to…" picker (Storage Access
// Framework), the share sheet, the print screen, and pictures and videos
// straight into the gallery. Implemented in MainActivity.kt on channel `zinemaker/files`.

import 'package:flutter/services.dart';

enum SaveOutcome { saved, declined, failed }

class SaveResult {
  const SaveResult(this.outcome, {this.location, this.message});
  final SaveOutcome outcome;
  final String? location;
  final String? message;
  bool get ok => outcome == SaveOutcome.saved;
}

typedef NamedFile = ({String name, Uint8List bytes});

abstract interface class PdfSaver {
  Future<SaveResult> save(Uint8List bytes, String fileName);

  /// Opens Android's share sheet with these files.
  Future<SaveResult> share(List<NamedFile> files);

  /// Opens Android's print screen and finishes when it closes. Declined means
  /// it was closed without printing.
  Future<SaveResult> printPdf(Uint8List bytes, String fileName, {required String paper, required bool twoSided});

  /// Puts pictures and videos in the gallery's AmaaZine album.
  Future<SaveResult> saveToGallery(List<NamedFile> files);
}

String _mime(String fileName) => switch (fileName.split('.').last) {
      'zip' => 'application/zip',
      'jpg' => 'image/jpeg',
      'png' => 'image/png',
      'mp4' => 'video/mp4',
      _ => 'application/pdf',
    };

class AndroidPdfSaver implements PdfSaver {
  const AndroidPdfSaver();

  static const channel = MethodChannel('zinemaker/files');

  @override
  Future<SaveResult> save(Uint8List bytes, String fileName) async {
    try {
      final uri = await channel.invokeMethod<String>('saveDocument', {'name': fileName, 'mime': _mime(fileName), 'bytes': bytes});
      if (uri == null) return const SaveResult(SaveOutcome.declined, message: 'Not saved yet.');
      return SaveResult(SaveOutcome.saved, location: uri);
    } on PlatformException catch (e) {
      return SaveResult(SaveOutcome.failed, message: 'Couldn’t save the file: ${e.message ?? e.code}');
    }
  }

  Future<SaveResult> _call(String method, Map<String, Object?> args, String problem) async {
    try {
      final done = await channel.invokeMethod<bool>(method, args) ?? false;
      return SaveResult(done ? SaveOutcome.saved : SaveOutcome.declined);
    } on PlatformException {
      return SaveResult(SaveOutcome.failed, message: problem);
    }
  }

  static List<Map<String, Object?>> _files(List<NamedFile> files) => [
        for (final f in files) {'name': f.name, 'mime': _mime(f.name), 'bytes': f.bytes},
      ];

  @override
  Future<SaveResult> share(List<NamedFile> files) =>
      _call('shareFiles', {'files': _files(files)}, 'Couldn’t open the share sheet.');

  @override
  Future<SaveResult> printPdf(Uint8List bytes, String fileName, {required String paper, required bool twoSided}) =>
      _call('printPdf', {'name': fileName, 'bytes': bytes, 'paper': paper, 'twoSided': twoSided},
          'This phone has no print screen. Save the PDF instead and print it from a computer.');

  @override
  Future<SaveResult> saveToGallery(List<NamedFile> files) =>
      _call('saveToGallery', {'files': _files(files)}, 'Couldn’t save to the gallery.');
}
