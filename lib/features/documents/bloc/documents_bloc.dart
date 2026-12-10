import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../core/storage/file_storage_repository.dart';
import '../data/documents_repository.dart';
import '../data/models/document_item.dart';

// Filter values besides category ids.
const String kFilterAll = 'all';
const String kFilterNoCategory = 'none';

// Events

sealed class DocumentsEvent {
  const DocumentsEvent();
}

/// Starts listening to the repository (initial load + live updates).
final class DocumentsSubscribed extends DocumentsEvent {
  const DocumentsSubscribed();
}

final class DocumentsSearchChanged extends DocumentsEvent {
  final String query;

  const DocumentsSearchChanged(this.query);
}

/// [filter] is [kFilterAll], [kFilterNoCategory] or a category id.
final class DocumentsFilterChanged extends DocumentsEvent {
  final String filter;

  const DocumentsFilterChanged(this.filter);
}

/// Sorts by [field]; choosing the active field again flips the direction.
final class DocumentsSortChanged extends DocumentsEvent {
  final DocumentSortField field;

  const DocumentsSortChanged(this.field);
}

final class DocumentsPageChanged extends DocumentsEvent {
  final int page;

  const DocumentsPageChanged(this.page);
}

final class DocumentDeleteRequested extends DocumentsEvent {
  final String id;

  const DocumentDeleteRequested(this.id);
}

// State

enum DocumentsStatus { loading, loaded, failure }

class DocumentsState {
  static const pageSize = 8;

  final DocumentsStatus status;
  final List<DocumentItem> documents;
  final String query;
  final String filter;
  final DocumentSortField sortField;
  final bool ascending;
  final int page;

  /// Error of the last failed operation, shown once as a SnackBar.
  final String? errorMessage;

  const DocumentsState({
    this.status = DocumentsStatus.loading,
    this.documents = const [],
    this.query = '',
    this.filter = kFilterAll,
    this.sortField = DocumentSortField.expiry,
    this.ascending = true,
    this.page = 0,
    this.errorMessage,
  });

  /// Documents matching search and filter, in the chosen order.
  List<DocumentItem> get filtered {
    final search = query.trim().toLowerCase();
    final result = documents.where((doc) {
      final matchesFilter = switch (filter) {
        kFilterAll => true,
        kFilterNoCategory => doc.categoryId == null,
        _ => doc.categoryId == filter,
      };
      return matchesFilter && doc.name.toLowerCase().contains(search);
    }).toList();

    int compare(DocumentItem a, DocumentItem b) => switch (sortField) {
      DocumentSortField.name => a.name.toLowerCase().compareTo(
        b.name.toLowerCase(),
      ),
      // "No expiry" always goes after dated documents.
      DocumentSortField.expiry => (a.expiryDate ?? DateTime(9999)).compareTo(
        b.expiryDate ?? DateTime(9999),
      ),
      DocumentSortField.updated => a.updatedAt.compareTo(b.updatedAt),
    };
    result.sort((a, b) => ascending ? compare(a, b) : compare(b, a));
    return result;
  }

  int get pageCount {
    final count = (filtered.length / pageSize).ceil();
    return count == 0 ? 1 : count;
  }

  /// The current page of [filtered].
  List<DocumentItem> get visible {
    final all = filtered;
    final safePage = page.clamp(0, pageCount - 1);
    return all.skip(safePage * pageSize).take(pageSize).toList();
  }

  DocumentsState copyWith({
    DocumentsStatus? status,
    List<DocumentItem>? documents,
    String? query,
    String? filter,
    DocumentSortField? sortField,
    bool? ascending,
    int? page,
    String? errorMessage,
  }) {
    return DocumentsState(
      status: status ?? this.status,
      documents: documents ?? this.documents,
      query: query ?? this.query,
      filter: filter ?? this.filter,
      sortField: sortField ?? this.sortField,
      ascending: ascending ?? this.ascending,
      page: page ?? this.page,
      errorMessage: errorMessage,
    );
  }
}

/// Loads the document list and keeps search, filter, sort and paging state.
class DocumentsBloc extends Bloc<DocumentsEvent, DocumentsState> {
  final DocumentsRepository _repository;
  final FileStorageRepository _fileStorage;
  final AppPreferences _preferences;

  DocumentsBloc({
    required DocumentsRepository repository,
    required FileStorageRepository fileStorage,
    required AppPreferences preferences,
  }) : _repository = repository,
       _fileStorage = fileStorage,
       _preferences = preferences,
       super(
         DocumentsState(
           filter: preferences.libraryFilter,
           sortField: preferences.librarySortField,
           ascending: preferences.librarySortAscending,
         ),
       ) {
    on<DocumentsSubscribed>(_onSubscribed);
    on<DocumentsSearchChanged>(
      (event, emit) => emit(state.copyWith(query: event.query, page: 0)),
    );
    on<DocumentsFilterChanged>(_onFilterChanged);
    on<DocumentsSortChanged>(_onSortChanged);
    on<DocumentsPageChanged>(
      (event, emit) => emit(state.copyWith(page: event.page)),
    );
    on<DocumentDeleteRequested>(_onDeleteRequested);
  }

  Future<void> _onSubscribed(
    DocumentsSubscribed event,
    Emitter<DocumentsState> emit,
  ) {
    return emit.forEach<List<DocumentItem>>(
      _repository.watchDocuments(),
      onData: (documents) =>
          state.copyWith(status: DocumentsStatus.loaded, documents: documents),
      onError: (_, _) => state.copyWith(
        status: DocumentsStatus.failure,
        errorMessage: 'Could not load documents.',
      ),
    );
  }

  Future<void> _onFilterChanged(
    DocumentsFilterChanged event,
    Emitter<DocumentsState> emit,
  ) async {
    emit(state.copyWith(filter: event.filter, page: 0));
    await _preferences.setLibraryFilter(event.filter);
  }

  Future<void> _onSortChanged(
    DocumentsSortChanged event,
    Emitter<DocumentsState> emit,
  ) async {
    final ascending = event.field == state.sortField ? !state.ascending : true;
    emit(state.copyWith(sortField: event.field, ascending: ascending, page: 0));
    await _preferences.setLibrarySort(event.field, ascending);
  }

  Future<void> _onDeleteRequested(
    DocumentDeleteRequested event,
    Emitter<DocumentsState> emit,
  ) async {
    final document = state.documents
        .where((doc) => doc.id == event.id)
        .firstOrNull;
    try {
      await _repository.deleteDocument(event.id);
    } catch (_) {
      emit(state.copyWith(errorMessage: 'Could not delete the document.'));
      return;
    }
    // FR 4.1.15: the record is gone, now remove its electronic copies.
    final paths = [
      for (final file in document?.files ?? const <DocumentFile>[])
        if (file.storagePath != null) file.storagePath!,
    ];
    if (paths.isEmpty) return;
    try {
      await _fileStorage.deleteDocumentFiles(paths);
    } on FileStorageException {
      emit(
        state.copyWith(
          errorMessage: 'The document was deleted, but its files were not.',
        ),
      );
    }
  }
}
