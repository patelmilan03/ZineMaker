// Saving a PDF on Android: the system "Save to…" picker (Storage Access
// Framework, ACTION_CREATE_DOCUMENT), so people choose Downloads, Drive or
// any folder. Implemented in MainActivity.kt on channel `zinemaker/files`.

import 'package:flutter/services.dart';

enum SaveOutcome { saved, declined, failed }

class SaveResult {
  const SaveResult(this.outcome, {this.location, this.message});
  final SaveOutcome outcome;
  final String? location;
  final String? message;
  bool get ok => outcome == SaveOutcome.saved;
}

abstract interface class PdfSaver {
  Future<SaveResult> save(Uint8List bytes, String fileName);
}

class AndroidPdfSaver implements PdfSaver {
  const AndroidPdfSaver();

  static const channel = MethodChannel('zinemaker/files');

  @override
  Future<SaveResult> save(Uint8List bytes, String fileName) async {
    try {
      final uri = await channel.invokeMethod<String>('saveDocument', {
        'name': fileName,
        'mime': switch (fileName.split('.').last) {
          'zip' => 'application/zip',
          'jpg' => 'image/jpeg',
          'png' => 'image/png',
          _ => 'application/pdf',
        },
        'bytes': bytes,
      });
      if (uri == null) return const SaveResult(SaveOutcome.declined, message: 'Not saved yet.');
      return SaveResult(SaveOutcome.saved, location: uri);
    } on PlatformException catch (e) {
      return SaveResult(SaveOutcome.failed, message: 'Couldn’t save the file: ${e.message ?? e.code}');
    }
  }
}
