import 'dart:typed_data';

import 'package:mydocs/core/storage/file_storage_repository.dart';
import 'package:mydocs/core/utils/file_saver.dart';

/// In-memory cloud storage that records what the BLoCs did.
class FakeFileStorage implements FileStorageRepository {
  final Map<String, Uint8List> files = {};
  final List<String> deleted = [];

  /// Upload number (1-based) that fails, to test error handling.
  int? failOnUpload;
  int _uploads = 0;

  @override
  Future<StoredFile> uploadDocumentFile({
    required String documentId,
    required String fileId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    _uploads++;
    if (_uploads == failOnUpload) {
      throw FileStorageException('Could not upload “$fileName”.');
    }
    final path = 'u1/$documentId/$fileId';
    files[path] = bytes;
    return StoredFile(path: path, url: 'https://storage.test/$path');
  }

  @override
  Future<Uint8List> downloadDocumentFile(String path) async {
    final bytes = files[path];
    if (bytes == null) throw const FileStorageException('Not found.');
    return bytes;
  }

  @override
  Future<void> deleteDocumentFiles(List<String> paths) async {
    deleted.addAll(paths);
    paths.forEach(files.remove);
  }

  @override
  Future<StoredFile> uploadAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    files['u1/avatar'] = bytes;
    return const StoredFile(
      path: 'u1/avatar',
      url: 'https://storage.test/u1/avatar',
    );
  }
}

class FakeFileSaver implements FileSaver {
  final Map<String, Uint8List> saved = {};
  bool cancel = false;

  @override
  Future<bool> save({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    if (cancel) return false;
    saved[fileName] = bytes;
    return true;
  }
}
