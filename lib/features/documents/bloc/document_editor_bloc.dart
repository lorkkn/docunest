import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/documents_repository.dart';
import '../data/models/document_item.dart';

/// Values entered in the add/edit document form.
class DocumentDraft {
  final String name;
  final String? categoryId;
  final DateTime issueDate;
  final DateTime? expiryDate;
  final List<DocumentFile> files;

  const DocumentDraft({
    required this.name,
    required this.categoryId,
    required this.issueDate,
    required this.expiryDate,
    required this.files,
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

final class DocumentEditorSaving extends DocumentEditorState {
  const DocumentEditorSaving();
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

/// Creates and updates documents (FR 4.1.12, 4.1.14).
class DocumentEditorBloc
    extends Bloc<DocumentEditorEvent, DocumentEditorState> {
  final DocumentsRepository _repository;
  final DateTime Function() _clock;

  DocumentEditorBloc(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const DocumentEditorInitial()) {
    on<DocumentCreateRequested>(_onCreate);
    on<DocumentUpdateRequested>(_onUpdate);
  }

  Future<void> _onCreate(
    DocumentCreateRequested event,
    Emitter<DocumentEditorState> emit,
  ) async {
    if (state is DocumentEditorSaving) return;
    emit(const DocumentEditorSaving());
    final now = _clock();
    final draft = event.draft;
    final document = DocumentItem(
      id: 'doc-${now.microsecondsSinceEpoch}',
      name: draft.name.trim(),
      categoryId: draft.categoryId,
      issueDate: draft.issueDate,
      expiryDate: draft.expiryDate,
      createdAt: now,
      updatedAt: now,
      files: draft.files,
    );
    try {
      await _repository.addDocument(document);
      emit(DocumentEditorSuccess(document, created: true));
    } catch (_) {
      emit(const DocumentEditorFailure('Could not save the document.'));
    }
  }

  Future<void> _onUpdate(
    DocumentUpdateRequested event,
    Emitter<DocumentEditorState> emit,
  ) async {
    if (state is DocumentEditorSaving) return;
    emit(const DocumentEditorSaving());
    final draft = event.draft;
    final document = event.original.copyWith(
      name: draft.name.trim(),
      categoryId: () => draft.categoryId,
      issueDate: draft.issueDate,
      expiryDate: () => draft.expiryDate,
      files: draft.files,
      updatedAt: _clock(),
    );
    try {
      await _repository.updateDocument(document);
      emit(DocumentEditorSuccess(document, created: false));
    } catch (_) {
      emit(const DocumentEditorFailure('Could not save the changes.'));
    }
  }
}
