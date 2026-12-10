import 'package:flutter_test/flutter_test.dart';
import 'package:mydocs/features/categories/data/local_categories_repository.dart';
import 'package:mydocs/features/documents/data/local_documents_repository.dart';
import 'package:mydocs/features/documents/data/models/document_item.dart';
import 'package:mydocs/features/documents/data/seed_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

DocumentItem _doc(String id, {String? categoryId}) {
  final now = DateTime(2026, 1, 1);
  return DocumentItem(
    id: id,
    name: 'Doc $id',
    categoryId: categoryId,
    issueDate: now,
    expiryDate: null,
    createdAt: now,
    updatedAt: now,
    files: const [
      DocumentFile(
        id: 'f',
        name: 'f.pdf',
        sizeBytes: 1,
        mimeType: 'application/pdf',
      ),
    ],
  );
}

void main() {
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  test('first launch seeds documents and categories', () async {
    final documents = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
    final categories = LocalCategoriesRepository(prefs: prefs, userId: 'u1');

    expect(
      (await documents.watchDocuments().first).length,
      SeedData.documents().length,
    );
    expect(
      (await categories.watchCategories().first).length,
      SeedData.categories.length,
    );
    expect(prefs.getString('documents_u1'), isNotNull);
  });

  test('CRUD survives a "restart" (new repository instance)', () async {
    final repo = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
    final initial = await repo.watchDocuments().first;

    await repo.addDocument(_doc('new'));
    await repo.updateDocument(_doc('new').copyWith(name: 'Renamed'));
    await repo.deleteDocument(initial.first.id);

    final reopened = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
    final docs = await reopened.watchDocuments().first;
    expect(docs.length, initial.length);
    expect(docs.first.name, 'Renamed');
    expect(docs.any((d) => d.id == initial.first.id), isFalse);
  });

  test('data is kept separately per user', () async {
    final a = LocalDocumentsRepository(prefs: prefs, userId: 'a');
    await a.addDocument(_doc('only-a'));
    final b = LocalDocumentsRepository(prefs: prefs, userId: 'b');
    final docsB = await b.watchDocuments().first;
    expect(docsB.any((d) => d.id == 'only-a'), isFalse);
  });

  test('clearCategory moves documents to "No category"', () async {
    final repo = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
    await repo.clearCategory('medical');
    final docs = await repo.watchDocuments().first;
    expect(docs.where((d) => d.categoryId == 'medical'), isEmpty);
    expect(docs.where((d) => d.categoryId == null), isNotEmpty);
  });

  test('watchDocuments emits after every change', () async {
    final repo = LocalDocumentsRepository(prefs: prefs, userId: 'u1');
    final emissions = <int>[];
    final sub = repo.watchDocuments().listen((d) => emissions.add(d.length));
    await Future<void>.delayed(Duration.zero);
    await repo.addDocument(_doc('x'));
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(emissions, [
      SeedData.documents().length,
      SeedData.documents().length + 1,
    ]);
  });

  test('expiry status uses the 90-day window', () {
    final now = DateTime(2026, 6, 1);
    DocumentItem withExpiry(DateTime? date) => DocumentItem(
      id: 'e',
      name: 'e',
      categoryId: null,
      issueDate: now,
      expiryDate: date,
      createdAt: now,
      updatedAt: now,
      files: const [],
    );

    expect(withExpiry(null).expiryStatus(now: now), ExpiryStatus.none);
    expect(
      withExpiry(DateTime(2026, 5, 31)).expiryStatus(now: now),
      ExpiryStatus.overdue,
    );
    expect(
      withExpiry(DateTime(2026, 8, 1)).expiryStatus(now: now),
      ExpiryStatus.upcoming,
    );
    expect(
      withExpiry(DateTime(2027, 1, 1)).expiryStatus(now: now),
      ExpiryStatus.valid,
    );
  });
}
