import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

/// Saves bytes as a file on the user's device (FR 4.1.17).
abstract interface class FileSaver {
  /// Returns false when the user cancelled the save dialog.
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  });
}

/// Web: the browser downloads the file. Windows: a "Save as" dialog opens.
class PlatformFileSaver implements FileSaver {
  const PlatformFileSaver();

  @override
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final uri = await FilePicker.saveFile(
      fileName: fileName,
      bytes: bytes,
      mimeType: mimeType,
      dialogTitle: 'Save a copy',
    );
    return uri != null;
  }
}
