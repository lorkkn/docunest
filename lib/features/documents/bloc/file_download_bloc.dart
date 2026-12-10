import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/storage/file_storage_repository.dart';
import '../../../core/utils/file_saver.dart';
import '../data/models/document_item.dart';

// Events

sealed class FileDownloadEvent {
  const FileDownloadEvent();
}

final class FileDownloadRequested extends FileDownloadEvent {
  final DocumentFile file;

  const FileDownloadRequested(this.file);
}

// States

sealed class FileDownloadState {
  const FileDownloadState();
}

final class FileDownloadIdle extends FileDownloadState {
  const FileDownloadIdle();
}

final class FileDownloadInProgress extends FileDownloadState {
  final DocumentFile file;

  const FileDownloadInProgress(this.file);
}

final class FileDownloadSuccess extends FileDownloadState {
  final DocumentFile file;

  const FileDownloadSuccess(this.file);
}

/// The user closed the "Save as" dialog without saving.
final class FileDownloadCancelled extends FileDownloadState {
  const FileDownloadCancelled();
}

final class FileDownloadFailure extends FileDownloadState {
  final String message;

  const FileDownloadFailure(this.message);
}

/// Downloads an electronic copy from cloud storage and saves it on the
/// device (FR 4.1.17).
class FileDownloadBloc extends Bloc<FileDownloadEvent, FileDownloadState> {
  final FileStorageRepository _fileStorage;
  final FileSaver _saver;

  FileDownloadBloc({
    required FileStorageRepository fileStorage,
    required FileSaver saver,
  }) : _fileStorage = fileStorage,
       _saver = saver,
       super(const FileDownloadIdle()) {
    on<FileDownloadRequested>(_onRequested);
  }

  Future<void> _onRequested(
    FileDownloadRequested event,
    Emitter<FileDownloadState> emit,
  ) async {
    if (state is FileDownloadInProgress) return;
    final file = event.file;
    final path = file.storagePath;
    if (path == null) {
      emit(
        const FileDownloadFailure(
          'This file was added before cloud storage and has no copy.',
        ),
      );
      return;
    }
    emit(FileDownloadInProgress(file));
    try {
      final bytes = await _fileStorage.downloadDocumentFile(path);
      final saved = await _saver.save(
        fileName: file.name,
        bytes: bytes,
        mimeType: file.mimeType,
      );
      emit(saved ? FileDownloadSuccess(file) : const FileDownloadCancelled());
    } on FileStorageException catch (e) {
      emit(FileDownloadFailure(e.message));
    } catch (_) {
      emit(const FileDownloadFailure('Could not save the file.'));
    }
  }
}
