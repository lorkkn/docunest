import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/storage/file_storage_repository.dart';
import '../data/documents_repository.dart';
import '../data/models/document_item.dart';

/// A file picked in the form that is not uploaded yet.
class PendingFile {
  final String name;
  final Uint8List bytes;
  final String mimeType;

  const PendingFile({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  int get sizeBytes => bytes.length;
}

/// Values entered in the add/edit document form.
class DocumentDraft {
  final String name;
  final String? categoryId;
  final DateTime issueDate;
  final DateTime? expiryDate;

  /// Already uploaded files the user kept; the ones left out are deleted.
  final List<DocumentFile> files;

  /// Newly picked files to upload on save.
  final List<PendingFile> newFiles;

  const DocumentDraft({
    required this.name,
    required this.categoryId,
    required this.issueDate,
    required this.expiryDate,
    required this.files,
    this.newFiles = const [],
  });
}

// Events

sealed class DocumentEditorEvent {
  const DocumentEditorEvent();
}

final class DocumentCreateRequested extends DocumentEditorEvent {
  final DocumentDraft draft;

  const DocumentCreateRequested(this.draft);
}

final class DocumentUpdateRequested extends DocumentEditorEvent {
  final DocumentItem original;
  final DocumentDraft draft;

  const DocumentUpdateRequested({required this.original, required this.draft});
}

// States

sealed class DocumentEditorState {
  const DocumentEditorState();
}

final class DocumentEditorInitial extends DocumentEditorState {
  const DocumentEditorInitial();
}

/// Saving; while files upload, [uploaded] of [total] are done.
final class DocumentEditorSaving extends DocumentEditorState {
  final int uploaded;
  final int total;

  const DocumentEditorSaving({this.uploaded = 0, this.total = 0});

  bool get isUploading => uploaded < total;
}

final class DocumentEditorSuccess extends DocumentEditorState {
  final DocumentItem document;
  final bool created;

  const DocumentEditorSuccess(this.document, {required this.created});
}

final class DocumentEditorFailure extends DocumentEditorState {
  final String message;

  const DocumentEditorFailure(this.message);
}

/// Creates and updates documents (FR 4.1.12, 4.1.14) and uploads their
/// electronic copies to cloud storage (FR 4.1.16).
///
/// Save order: upload new files → write the Firestore record → delete files
/// the user removed. If something fails, files uploaded by this attempt are
/// deleted again, so storage holds no orphans.
class DocumentEditorBloc
    extends Bloc<DocumentEditorEvent, DocumentEditorState> {
  final DocumentsRepository _repository;
  final FileStorageRepository _fileStorage;
  final DateTime Function() _clock;

  DocumentEditorBloc(
    this._repository, {
    required FileStorageRepository fileStorage,
    DateTime Function()? clock,
  }) : _fileStorage = fileStorage,
       _clock = clock ?? DateTime.now,
       super(const DocumentEditorInitial()) {
    on<DocumentCreateRequested>(_onCreate);
    on<DocumentUpdateRequested>(_onUpdate);
  }

  Future<void> _onCreate(
    DocumentCreateRequested event,
    Emitter<DocumentEditorState> emit,
  ) async {
    if (state is DocumentEditorSaving) return;
    final now = _clock();
    final draft = event.draft;
    final id = 'doc-${now.microsecondsSinceEpoch}';
    await _save(
      emit,
      documentId: id,
      draft: draft,
      created: true,
      build: (files) => DocumentItem(
        id: id,
        name: draft.name.trim(),
        categoryId: draft.categoryId,
        issueDate: draft.issueDate,
        expiryDate: draft.expiryDate,
        createdAt: now,
        updatedAt: now,
        files: files,
      ),
      write: _repository.addDocument,
      failureMessage: 'Could not save the document.',
    );
  }

  Future<void> _onUpdate(
    DocumentUpdateRequested event,
    Emitter<DocumentEditorState> emit,
  ) async {
    if (state is DocumentEditorSaving) return;
    final draft = event.draft;
    final keptIds = {for (final file in draft.files) file.id};
    final removed = [
      for (final file in event.original.files)
        if (!keptIds.contains(file.id) && file.storagePath != null)
          file.storagePath!,
    ];
    await _save(
      emit,
      documentId: event.original.id,
      draft: draft,
      created: false,
      build: (files) => event.original.copyWith(
        name: draft.name.trim(),
        categoryId: () => draft.categoryId,
        issueDate: draft.issueDate,
        expiryDate: () => draft.expiryDate,
        files: files,
        updatedAt: _clock(),
      ),
      write: _repository.updateDocument,
      failureMessage: 'Could not save the changes.',
      removedPaths: removed,
    );
  }

  Future<void> _save(
    Emitter<DocumentEditorState> emit, {
    required String documentId,
    required DocumentDraft draft,
    required bool created,
    required DocumentItem Function(List<DocumentFile> files) build,
    required Future<void> Function(DocumentItem document) write,
    required String failureMessage,
    List<String> removedPaths = const [],
  }) async {
    final total = draft.newFiles.length;
    emit(DocumentEditorSaving(total: total));
    final uploaded = <DocumentFile>[];
    try {
      for (final pending in draft.newFiles) {
        final fileId =
            'file-${_clock().microsecondsSinceEpoch}-${uploaded.length}';
        final stored = await _fileStorage.uploadDocumentFile(
          documentId: documentId,
          fileId: fileId,
          fileName: pending.name,
          bytes: pending.bytes,
          mimeType: pending.mimeType,
        );
        uploaded.add(
          DocumentFile(
            id: fileId,
            name: pending.name,
            sizeBytes: pending.sizeBytes,
            mimeType: pending.mimeType,
            storagePath: stored.path,
            url: stored.url,
          ),
        );
        emit(DocumentEditorSaving(uploaded: uploaded.length, total: total));
      }
      final document = build([...draft.files, ...uploaded]);
      await write(document);
      await _deleteQuietly(removedPaths);
      emit(DocumentEditorSuccess(document, created: created));
    } on FileStorageException catch (e) {
      await _deleteQuietly([for (final f in uploaded) f.storagePath!]);
      emit(DocumentEditorFailure(e.message));
    } catch (_) {
      await _deleteQuietly([for (final f in uploaded) f.storagePath!]);
      emit(DocumentEditorFailure(failureMessage));
    }
  }

  /// Best-effort cleanup: the record is already consistent without it.
  Future<void> _deleteQuietly(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _fileStorage.deleteDocumentFiles(paths);
    } catch (_) {}
  }
}
