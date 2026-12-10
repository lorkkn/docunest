import 'dart:typed_data';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mydocs/core/storage/app_preferences.dart';
import 'package:mydocs/features/categories/bloc/categories_bloc.dart';
import 'package:mydocs/features/categories/data/local_categories_repository.dart';
import 'package:mydocs/features/documents/bloc/document_editor_bloc.dart';
import 'package:mydocs/features/documents/bloc/documents_bloc.dart';
import 'package:mydocs/features/documents/bloc/file_download_bloc.dart';
import 'package:mydocs/features/documents/data/local_documents_repository.dart';
import 'package:mydocs/features/documents/data/models/document_item.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

void main() {
  late SharedPreferences prefs;
  late LocalDocumentsRepository documents;
  late FakeFileStorage storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    documents = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
    storage = FakeFileStorage();
  });

  DocumentsBloc buildBloc() => DocumentsBloc(
    repository: documents,
    fileStorage: storage,
    preferences: AppPreferences(prefs),
  );

  final pdfBytes = Uint8List.fromList([37, 80, 68, 70]);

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
      verify: (bloc) =>
          expect(bloc.state.documents.any((d) => d.id == 'passport'), isFalse),
    );

    blocTest<DocumentsBloc, DocumentsState>(
      'deleting a document also deletes its stored files (FR 4.1.15)',
      build: buildBloc,
      setUp: () => documents.addDocument(
        DocumentItem(
          id: 'stored',
          name: 'Stored',
          categoryId: null,
          issueDate: DateTime(2026),
          expiryDate: null,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          files: const [
            DocumentFile(
              id: 'f1',
              name: 'scan.pdf',
              sizeBytes: 4,
              mimeType: 'application/pdf',
              storagePath: 'u1/stored/f1.pdf',
              url: 'https://storage.test/u1/stored/f1.pdf',
            ),
          ],
        ),
      ),
      act: (bloc) async {
        bloc.add(const DocumentsSubscribed());
        await Future<void>.delayed(const Duration(milliseconds: 20));
        bloc.add(const DocumentDeleteRequested('stored'));
      },
      wait: const Duration(milliseconds: 50),
      verify: (bloc) {
        expect(bloc.state.documents.any((d) => d.id == 'stored'), isFalse);
        expect(storage.deleted, ['u1/stored/f1.pdf']);
      },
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
      build: () => DocumentEditorBloc(documents, fileStorage: storage),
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
        fileStorage: storage,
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

    blocTest<DocumentEditorBloc, DocumentEditorState>(
      'uploads new files with progress, then saves links (FR 4.1.16)',
      build: () => DocumentEditorBloc(documents, fileStorage: storage),
      act: (bloc) => bloc.add(
        DocumentCreateRequested(
          DocumentDraft(
            name: 'Scans',
            categoryId: null,
            issueDate: DateTime(2026),
            expiryDate: null,
            files: const [],
            newFiles: [
              PendingFile(
                name: 'page-1.pdf',
                bytes: pdfBytes,
                mimeType: 'application/pdf',
              ),
              PendingFile(
                name: 'page-2.pdf',
                bytes: pdfBytes,
                mimeType: 'application/pdf',
              ),
            ],
          ),
        ),
      ),
      expect: () => [
        isA<DocumentEditorSaving>().having((s) => s.uploaded, 'uploaded', 0),
        isA<DocumentEditorSaving>().having((s) => s.uploaded, 'uploaded', 1),
        isA<DocumentEditorSaving>().having((s) => s.uploaded, 'uploaded', 2),
        isA<DocumentEditorSuccess>(),
      ],
      verify: (_) async {
        final saved = (await documents.watchDocuments().first).first;
        expect(saved.files.map((f) => f.name), ['page-1.pdf', 'page-2.pdf']);
        expect(saved.files.every((f) => f.isStored), isTrue);
        expect(storage.files.length, 2);
      },
    );

    blocTest<DocumentEditorBloc, DocumentEditorState>(
      'failed upload removes already uploaded files and saves nothing',
      build: () =>
          DocumentEditorBloc(documents, fileStorage: storage..failOnUpload = 2),
      act: (bloc) => bloc.add(
        DocumentCreateRequested(
          DocumentDraft(
            name: 'Broken',
            categoryId: null,
            issueDate: DateTime(2026),
            expiryDate: null,
            files: const [],
            newFiles: [
              for (final name in ['a.pdf', 'b.pdf'])
                PendingFile(
                  name: name,
                  bytes: pdfBytes,
                  mimeType: 'application/pdf',
                ),
            ],
          ),
        ),
      ),
      skip: 2,
      expect: () => [isA<DocumentEditorFailure>()],
      verify: (_) async {
        expect(storage.files, isEmpty);
        final docs = await documents.watchDocuments().first;
        expect(docs.any((d) => d.name == 'Broken'), isFalse);
      },
    );

    blocTest<DocumentEditorBloc, DocumentEditorState>(
      'removing a stored file in edit mode deletes it from storage',
      build: () => DocumentEditorBloc(documents, fileStorage: storage),
      act: (bloc) {
        const stored = DocumentFile(
          id: 'f1',
          name: 'old.pdf',
          sizeBytes: 4,
          mimeType: 'application/pdf',
          storagePath: 'u1/doc/f1.pdf',
          url: 'https://storage.test/u1/doc/f1.pdf',
        );
        final original = DocumentItem(
          id: 'doc',
          name: 'Doc',
          categoryId: null,
          issueDate: DateTime(2026),
          expiryDate: null,
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
          files: const [stored],
        );
        bloc.add(
          DocumentUpdateRequested(
            original: original,
            draft: DocumentDraft(
              name: 'Doc',
              categoryId: null,
              issueDate: DateTime(2026),
              expiryDate: null,
              files: const [],
              newFiles: [
                PendingFile(
                  name: 'new.pdf',
                  bytes: pdfBytes,
                  mimeType: 'application/pdf',
                ),
              ],
            ),
          ),
        );
      },
      skip: 2,
      expect: () => [
        isA<DocumentEditorSuccess>().having(
          (s) => s.document.files.map((f) => f.name),
          'files',
          ['new.pdf'],
        ),
      ],
      verify: (_) => expect(storage.deleted, ['u1/doc/f1.pdf']),
    );
  });

  group('FileDownloadBloc', () {
    const file = DocumentFile(
      id: 'f1',
      name: 'scan.pdf',
      sizeBytes: 4,
      mimeType: 'application/pdf',
      storagePath: 'u1/doc/f1.pdf',
      url: 'https://storage.test/u1/doc/f1.pdf',
    );
    late FakeFileSaver saver;

    setUp(() {
      saver = FakeFileSaver();
      storage.files['u1/doc/f1.pdf'] = pdfBytes;
    });

    blocTest<FileDownloadBloc, FileDownloadState>(
      'downloads the file and saves it on the device (FR 4.1.17)',
      build: () => FileDownloadBloc(fileStorage: storage, saver: saver),
      act: (bloc) => bloc.add(const FileDownloadRequested(file)),
      expect: () => [isA<FileDownloadInProgress>(), isA<FileDownloadSuccess>()],
      verify: (_) => expect(saver.saved['scan.pdf'], pdfBytes),
    );

    blocTest<FileDownloadBloc, FileDownloadState>(
      'reports a cancelled save dialog',
      build: () =>
          FileDownloadBloc(fileStorage: storage, saver: saver..cancel = true),
      act: (bloc) => bloc.add(const FileDownloadRequested(file)),
      expect: () => [
        isA<FileDownloadInProgress>(),
        isA<FileDownloadCancelled>(),
      ],
    );

    blocTest<FileDownloadBloc, FileDownloadState>(
      'fails for an old entry without a stored copy',
      build: () => FileDownloadBloc(fileStorage: storage, saver: saver),
      act: (bloc) => bloc.add(
        const FileDownloadRequested(
          DocumentFile(
            id: 'x',
            name: 'old.pdf',
            sizeBytes: 1,
            mimeType: 'application/pdf',
          ),
        ),
      ),
      expect: () => [isA<FileDownloadFailure>()],
    );
  });

  group('AttachmentRules', () {
    test('accepts PDF/JPG/PNG up to 10 MB only', () {
      expect(AttachmentRules.validate('scan.PDF', 1024), isNull);
      expect(AttachmentRules.validate('photo.jpeg', 1024), isNull);
      expect(AttachmentRules.validate('notes.docx', 1024), contains('not a'));
      expect(
        AttachmentRules.validate('big.png', AttachmentRules.maxBytes + 1),
        contains('10 MB'),
      );
    });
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
