import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/local_collection.dart';
import 'documents_repository.dart';
import 'models/document_item.dart';
import 'seed_data.dart';

/// Stores documents as JSON in SharedPreferences, separately for each user.
class LocalDocumentsRepository implements DocumentsRepository {
  final LocalCollection<DocumentItem> _collection;

  LocalDocumentsRepository({
    required SharedPreferences prefs,
    required String userId,
  }) : _collection = LocalCollection<DocumentItem>(
         prefs: prefs,
         key: 'documents_$userId',
         toJson: (item) => item.toJson(),
         fromJson: DocumentItem.fromJson,
         seed: () => SeedData.documents(),
       );

  @override
  Stream<List<DocumentItem>> watchDocuments() => _collection.watch();

  @override
  Future<void> addDocument(DocumentItem document) =>
      _collection.update((items) => [document, ...items]);

  @override
  Future<void> updateDocument(DocumentItem document) => _collection.update(
    (items) => [
      for (final item in items) item.id == document.id ? document : item,
    ],
  );

  @override
  Future<void> deleteDocument(String id) => _collection.update(
    (items) => items.where((item) => item.id != id).toList(),
  );

  @override
  Future<void> clearCategory(String categoryId) => _collection.update(
    (items) => [
      for (final item in items)
        item.categoryId == categoryId
            ? item.copyWith(categoryId: () => null)
            : item,
    ],
  );

  Future<void> dispose() => _collection.dispose();
}
