import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mydocs/core/storage/app_preferences.dart';
import 'package:mydocs/features/categories/bloc/categories_bloc.dart';
import 'package:mydocs/features/categories/data/local_categories_repository.dart';
import 'package:mydocs/features/documents/bloc/document_editor_bloc.dart';
import 'package:mydocs/features/documents/bloc/documents_bloc.dart';
import 'package:mydocs/features/documents/data/local_documents_repository.dart';
import 'package:mydocs/features/documents/data/models/document_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences prefs;
  late LocalDocumentsRepository documents;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    documents = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
  });

  DocumentsBloc buildBloc() => DocumentsBloc(
        repository: documents,
        preferences: AppPreferences(prefs),
      );

  group('DocumentsBloc', () {
    blocTest<DocumentsBloc, DocumentsState>(
      'loads documents from the repository',
      build: buildBloc,
      act: (bloc) => bloc.add(const DocumentsSubscribed()),
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.status, DocumentsStatus.loaded);
        expect(bloc.state.documents, isNotEmpty);
      },
    );

    blocTest<DocumentsBloc, DocumentsState>(
      'filters by category and search query',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const DocumentsSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc
          ..add(const DocumentsFilterChanged('medical'))
          ..add(const DocumentsSearchChanged('dental'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final names = bloc.state.filtered.map((d) => d.name).toList();
        expect(names, ['Dental Records']);
        // The filter is remembered for the next launch.
        expect(AppPreferences(prefs).libraryFilter, 'medical');
      },
    );

    blocTest<DocumentsBloc, DocumentsState>(
      'sorting by name toggles direction on second tap',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const DocumentsSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const DocumentsSortChanged(DocumentSortField.name));
        await Future<void>.delayed(const Duration(milliseconds: 10));
        bloc.add(const DocumentsSortChanged(DocumentSortField.name));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        final names = bloc.state.filtered.map((d) => d.name).toList();
        final expected = [...names]
          ..sort((a, b) => b.toLowerCase().compareTo(a.toLowerCase()));
        expect(bloc.state.ascending, isFalse);
        expect(names, expected);
      },
    );

    blocTest<DocumentsBloc, DocumentsState>(
      'paginates 8 documents per page',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const DocumentsSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const DocumentsPageChanged(1));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.pageCount, 2);
        expect(bloc.state.visible.length, bloc.state.documents.length - 8);
      },
    );

    blocTest<DocumentsBloc, DocumentsState>(
      'deleting a document updates the list',
      build: buildBloc,
      act: (bloc) async {
        bloc.add(const DocumentsSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const DocumentDeleteRequested('passport'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) => expect(
        bloc.state.documents.any((d) => d.id == 'passport'),
        isFalse,
      ),
    );
  });

  group('DocumentEditorBloc', () {
    final draft = DocumentDraft(
      name: '  Travel Insurance ',
      categoryId: 'finance',
      issueDate: DateTime(2026, 1, 1),
      expiryDate: DateTime(2027, 1, 1),
      files: const [
        DocumentFile(
          id: 'f1',
          name: 'policy.pdf',
          sizeBytes: 1024,
          mimeType: 'application/pdf',
        ),
      ],
    );

    blocTest<DocumentEditorBloc, DocumentEditorState>(
      'creates a document: Saving → Success',
      build: () => DocumentEditorBloc(documents),
      act: (bloc) => bloc.add(DocumentCreateRequested(draft)),
      expect: () => [
        isA<DocumentEditorSaving>(),
        isA<DocumentEditorSuccess>()
            .having((s) => s.created, 'created', isTrue)
            .having((s) => s.document.name, 'trimmed name', 'Travel Insurance'),
      ],
      verify: (_) async {
        final docs = await documents.watchDocuments().first;
        expect(docs.first.name, 'Travel Insurance');
      },
    );

    blocTest<DocumentEditorBloc, DocumentEditorState>(
      'updates a document and its "updated" time',
      build: () => DocumentEditorBloc(
        documents,
        clock: () => DateTime(2030, 1, 1),
      ),
      act: (bloc) async {
        final original = (await documents.watchDocuments().first).first;
        bloc.add(DocumentUpdateRequested(original: original, draft: draft));
      },
      expect: () => [
        isA<DocumentEditorSaving>(),
        isA<DocumentEditorSuccess>()
            .having((s) => s.created, 'created', isFalse)
            .having((s) => s.document.updatedAt, 'updatedAt', DateTime(2030)),
      ],
    );
  });

  group('CategoriesBloc', () {
    blocTest<CategoriesBloc, CategoriesState>(
      'deleting a category moves its documents to "No category"',
      build: () => CategoriesBloc(
        categories: LocalCategoriesRepository(prefs: prefs, userId: 'u1'),
        documents: documents,
      ),
      act: (bloc) async {
        bloc.add(const CategoriesSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const CategoryDeleted('medical'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) async {
        expect(bloc.state.byId('medical'), isNull);
        final docs = await documents.watchDocuments().first;
        expect(docs.where((d) => d.categoryId == 'medical'), isEmpty);
      },
    );

    blocTest<CategoriesBloc, CategoriesState>(
      'rejects a duplicate category name',
      build: () => CategoriesBloc(
        categories: LocalCategoriesRepository(prefs: prefs, userId: 'u1'),
        documents: documents,
      ),
      act: (bloc) async {
        bloc.add(const CategoriesSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const CategoryAdded(name: 'medical', iconKey: 'folder'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.errorMessage, contains('already exists'));
        expect(bloc.state.categories.length, 6);
      },
    );
  });
}
