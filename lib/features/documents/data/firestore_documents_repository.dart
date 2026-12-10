import 'package:cloud_firestore/cloud_firestore.dart';

import 'documents_repository.dart';
import 'models/document_item.dart';

/// Stores documents in Cloud Firestore: `users/{uid}/documents/{documentId}`.
///
/// Security rules allow access only to the signed-in owner (`uid`).
class FirestoreDocumentsRepository implements DocumentsRepository {
  final CollectionReference<DocumentItem> _documents;

  FirestoreDocumentsRepository({
    required FirebaseFirestore firestore,
    required String userId,
  }) : _documents = firestore
           .collection('users')
           .doc(userId)
           .collection('documents')
           .withConverter<DocumentItem>(
             fromFirestore: (snapshot, _) =>
                 DocumentItem.fromFirestore(snapshot.id, snapshot.data()!),
             toFirestore: (document, _) => document.toFirestore(),
           );

  /// Real-time list; Firestore re-emits after every local or remote change.
  @override
  Stream<List<DocumentItem>> watchDocuments() => _documents
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((snapshot) => [for (final doc in snapshot.docs) doc.data()]);

  @override
  Future<void> addDocument(DocumentItem document) =>
      _documents.doc(document.id).set(document);

  @override
  Future<void> updateDocument(DocumentItem document) =>
      _documents.doc(document.id).set(document);

  @override
  Future<void> deleteDocument(String id) => _documents.doc(id).delete();

  @override
  Future<void> clearCategory(String categoryId) async {
    final snapshot = await _documents
        .where('categoryId', isEqualTo: categoryId)
        .get();
    if (snapshot.docs.isEmpty) return;
    final batch = _documents.firestore.batch();
    for (final doc in snapshot.docs) {
      batch.update(doc.reference, {'categoryId': null});
    }
    await batch.commit();
  }
}
