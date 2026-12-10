import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

/// A file saved in cloud storage: its key inside the bucket and public link.
class StoredFile {
  final String path;
  final String url;

  const StoredFile({required this.path, required this.url});
}

/// Error with a user-friendly message, thrown by [FileStorageRepository].
class FileStorageException implements Exception {
  final String message;

  const FileStorageException(this.message);

  @override
  String toString() => message;
}

/// Cloud storage for document copies (FR 4.1.16, 4.1.17) and profile photos
/// (FR 4.1.6). One instance serves one signed-in user.
abstract interface class FileStorageRepository {
  Future<StoredFile> uploadDocumentFile({
    required String documentId,
    required String fileId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  });

  Future<Uint8List> downloadDocumentFile(String path);

  Future<void> deleteDocumentFiles(List<String> paths);

  /// Replaces the user's profile photo and returns its new link.
  Future<StoredFile> uploadAvatar({
    required Uint8List bytes,
    required String mimeType,
  });
}

/// [FileStorageRepository] backed by Supabase Storage (lab 6, task 8b).
///
/// Buckets (public): `documents` — `{uid}/{documentId}/{fileId}.{ext}`,
/// `avatars` — `{uid}/avatar`. Keys use generated ids instead of the original
/// names: Supabase rejects non-ASCII keys, and ids make links hard to guess.
/// The original name is kept in Firestore next to the key.
class SupabaseFileStorageRepository implements FileStorageRepository {
  static const documentsBucket = 'documents';
  static const avatarsBucket = 'avatars';

  final SupabaseStorageClient? _storage;
  final String _userId;
  final DateTime Function() _clock;

  /// [storage] is null when Supabase is not configured; every call then
  /// fails with a clear message instead of crashing the app.
  SupabaseFileStorageRepository({
    required SupabaseStorageClient? storage,
    required String userId,
    DateTime Function()? clock,
  }) : _storage = storage,
       _userId = userId,
       _clock = clock ?? DateTime.now;

  SupabaseStorageClient get _client {
    final storage = _storage;
    if (storage == null) {
      throw const FileStorageException('Cloud storage is not configured.');
    }
    return storage;
  }

  @override
  Future<StoredFile> uploadDocumentFile({
    required String documentId,
    required String fileId,
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final path = '$_userId/$documentId/$fileId${_extension(fileName)}';
    final bucket = _client.from(documentsBucket);
    await _guard(
      () => bucket.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: mimeType),
      ),
      'Could not upload “$fileName”.',
    );
    return StoredFile(path: path, url: bucket.getPublicUrl(path));
  }

  @override
  Future<Uint8List> downloadDocumentFile(String path) => _guard(
    () => _client.from(documentsBucket).download(path),
    'Could not download the file.',
  );

  @override
  Future<void> deleteDocumentFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    await _guard(
      () => _client.from(documentsBucket).remove(paths),
      'Could not delete the attached files.',
    );
  }

  @override
  Future<StoredFile> uploadAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final path = '$_userId/avatar';
    final bucket = _client.from(avatarsBucket);
    await _guard(
      () => bucket.uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: mimeType, upsert: true),
      ),
      'Could not upload the photo.',
    );
    // The key never changes, so a version parameter bypasses cached copies.
    final version = _clock().millisecondsSinceEpoch;
    return StoredFile(
      path: path,
      url: '${bucket.getPublicUrl(path)}?v=$version',
    );
  }

  static String _extension(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return dot == -1 ? '' : fileName.substring(dot).toLowerCase();
  }

  static Future<T> _guard<T>(
    Future<T> Function() action,
    String message,
  ) async {
    try {
      return await action();
    } on FileStorageException {
      rethrow;
    } on StorageException catch (e) {
      throw FileStorageException('$message ${e.message}');
    } catch (_) {
      throw FileStorageException('$message Check your internet connection.');
    }
  }
}
