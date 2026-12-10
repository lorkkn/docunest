import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mydocs/features/categories/data/firestore_categories_repository.dart';
import 'package:mydocs/features/categories/data/models/category_item.dart';
import 'package:mydocs/features/documents/data/firestore_documents_repository.dart';
import 'package:mydocs/features/documents/data/models/document_item.dart';
import 'package:mydocs/features/profile/data/user_profile_repository.dart';

DocumentItem _document(String id, {String? categoryId, DateTime? updated}) =>
    DocumentItem(
      id: id,
      name: 'Document $id',
      categoryId: categoryId,
      issueDate: DateTime(2025, 3, 1),
      expiryDate: id == 'forever' ? null : DateTime(2030, 3, 1),
      createdAt: DateTime(2026, 1, 1),
      updatedAt: updated ?? DateTime(2026, 1, 1),
      files: const [
        DocumentFile(
          id: 'f1',
          name: 'scan.pdf',
          sizeBytes: 2048,
          mimeType: 'application/pdf',
          storagePath: 'u1/doc/f1.pdf',
          url: 'https://storage.test/u1/doc/f1.pdf',
        ),
      ],
    );

void main() {
  late FakeFirebaseFirestore firestore;

  setUp(() => firestore = FakeFirebaseFirestore());

  group('FirestoreDocumentsRepository', () {
    late FirestoreDocumentsRepository repository;

    setUp(
      () => repository = FirestoreDocumentsRepository(
        firestore: firestore,
        userId: 'u1',
      ),
    );

    test('stores documents under users/{uid}/documents', () async {
      await repository.addDocument(_document('passport'));

      final raw = await firestore.doc('users/u1/documents/passport').get();
      expect(raw.data()!['name'], 'Document passport');
      expect(raw.data()!['issueDate'], isA<Timestamp>());
      expect(
        (raw.data()!['files'] as List).single['storagePath'],
        'u1/doc/f1.pdf',
      );
    });

    test('round-trips all fields, including "No expiry"', () async {
      await repository.addDocument(_document('forever', categoryId: 'legal'));

      final loaded = (await repository.watchDocuments().first).single;
      expect(loaded.id, 'forever');
      expect(loaded.categoryId, 'legal');
      expect(loaded.expiryDate, isNull);
      expect(loaded.issueDate, DateTime(2025, 3, 1));
      expect(loaded.files.single.url, 'https://storage.test/u1/doc/f1.pdf');
    });

    test('lists the most recently updated first; update and delete', () async {
      await repository.addDocument(_document('a', updated: DateTime(2026, 1)));
      await repository.addDocument(_document('b', updated: DateTime(2026, 2)));
      expect((await repository.watchDocuments().first).map((d) => d.id), [
        'b',
        'a',
      ]);

      await repository.updateDocument(
        _document('a', updated: DateTime(2026, 3)).copyWith(name: 'Renamed'),
      );
      await repository.deleteDocument('b');
      final docs = await repository.watchDocuments().first;
      expect(docs.map((d) => d.name), ['Renamed']);
    });

    test('clearCategory moves documents to "No category"', () async {
      await repository.addDocument(_document('a', categoryId: 'medical'));
      await repository.addDocument(_document('b', categoryId: 'finance'));

      await repository.clearCategory('medical');

      final docs = await repository.watchDocuments().first;
      final byId = {for (final d in docs) d.id: d.categoryId};
      expect(byId, {'a': null, 'b': 'finance'});
    });

    test('keeps data separately per user', () async {
      await repository.addDocument(_document('mine'));
      final other = FirestoreDocumentsRepository(
        firestore: firestore,
        userId: 'u2',
      );
      expect(await other.watchDocuments().first, isEmpty);
    });
  });

  group('FirestoreCategoriesRepository', () {
    late FirestoreCategoriesRepository repository;

    setUp(
      () => repository = FirestoreCategoriesRepository(
        firestore: firestore,
        userId: 'u1',
      ),
    );

    test('seeds the six default categories once, in order', () async {
      final first = await repository.watchCategories().first;
      expect(first.length, 6);
      expect(first.first.id, 'id-passports');

      await repository.deleteCategory(first.first.id);
      final again = await FirestoreCategoriesRepository(
        firestore: firestore,
        userId: 'u1',
      ).watchCategories().first;
      expect(again.length, 5, reason: 'deleted defaults are not re-created');
    });

    test('add and update keep the card order', () async {
      await repository.watchCategories().first;
      await repository.addCategory(
        const CategoryItem(
          id: 'travel',
          name: 'Travel',
          description: '',
          iconKey: 'folder',
          toneKey: 'blue',
        ),
      );
      await repository.updateCategory(
        const CategoryItem(
          id: 'travel',
          name: 'Trips',
          description: '',
          iconKey: 'folder',
          toneKey: 'blue',
        ),
      );
      final categories = await repository.watchCategories().first;
      expect(categories.last.name, 'Trips');
      expect(categories.length, 7);
    });
  });

  group('FirestoreUserProfileRepository', () {
    test('creates users/{uid} and keeps createdAt on update', () async {
      var now = DateTime(2026, 1, 1);
      final repository = FirestoreUserProfileRepository(
        firestore: firestore,
        clock: () => now,
      );
      const profile = UserProfile(
        uid: 'u1',
        displayName: 'Test User',
        email: 'test@example.com',
      );
      await repository.saveProfile(profile);
      now = DateTime(2026, 2, 1);
      await repository.saveProfile(
        const UserProfile(
          uid: 'u1',
          displayName: 'Renamed',
          email: 'test@example.com',
          photoUrl: 'https://storage.test/u1/avatar',
        ),
      );

      final raw = (await firestore.doc('users/u1').get()).data()!;
      expect((raw['createdAt'] as Timestamp).toDate(), DateTime(2026, 1, 1));
      expect((raw['updatedAt'] as Timestamp).toDate(), DateTime(2026, 2, 1));
      final loaded = await repository.getProfile('u1');
      expect(loaded!.displayName, 'Renamed');
      expect(loaded.photoUrl, 'https://storage.test/u1/avatar');
    });
  });
}
