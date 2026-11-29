import 'models/document_item.dart';

/// Access to the signed-in user's documents.
///
/// Lab 5 uses [LocalDocumentsRepository] (SharedPreferences); lab 6 adds a
/// Firestore implementation without changing BLoCs or UI.
abstract interface class DocumentsRepository {
  /// Emits the full list now and again after every change.
  Stream<List<DocumentItem>> watchDocuments();

  Future<void> addDocument(DocumentItem document);

  Future<void> updateDocument(DocumentItem document);

  Future<void> deleteDocument(String id);

  /// Moves every document of [categoryId] to "No category".
  Future<void> clearCategory(String categoryId);
}
