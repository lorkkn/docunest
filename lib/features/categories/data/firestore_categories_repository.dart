import 'package:cloud_firestore/cloud_firestore.dart';

import '../../documents/data/seed_data.dart';
import 'categories_repository.dart';
import 'models/category_item.dart';

/// Stores categories in Cloud Firestore: `users/{uid}/categories/{categoryId}`.
///
/// On the user's first visit the six default categories are created once;
/// the `categoriesSeeded` flag in `users/{uid}` prevents seeding them again
/// after the user deletes them.
class FirestoreCategoriesRepository implements CategoriesRepository {
  final DocumentReference<Map<String, dynamic>> _user;
  final CollectionReference<Map<String, dynamic>> _categories;
  final DateTime Function() _clock;

  FirestoreCategoriesRepository({
    required FirebaseFirestore firestore,
    required String userId,
    DateTime Function()? clock,
  }) : _user = firestore.collection('users').doc(userId),
       _categories = firestore
           .collection('users')
           .doc(userId)
           .collection('categories'),
       _clock = clock ?? DateTime.now;

  @override
  Stream<List<CategoryItem>> watchCategories() async* {
    await _seedDefaultsOnce();
    yield* _categories
        .orderBy('createdAt')
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs)
              CategoryItem.fromFirestore(doc.id, doc.data()),
          ],
        );
  }

  @override
  Future<void> addCategory(CategoryItem category) =>
      _categories.doc(category.id).set({
        ...category.toFirestore(),
        'createdAt': Timestamp.fromDate(_clock()),
      });

  /// Keeps `createdAt`, so the card stays in its place.
  @override
  Future<void> updateCategory(CategoryItem category) =>
      _categories.doc(category.id).update(category.toFirestore());

  @override
  Future<void> deleteCategory(String id) => _categories.doc(id).delete();

  Future<void> _seedDefaultsOnce() async {
    final user = await _user.get();
    if (user.data()?['categoriesSeeded'] == true) return;
    final batch = _user.firestore.batch();
    final defaults = SeedData.categories;
    // Just before "now", so categories the user adds later come after them.
    final base = _clock().millisecondsSinceEpoch - defaults.length;
    for (var i = 0; i < defaults.length; i++) {
      batch.set(_categories.doc(defaults[i].id), {
        ...defaults[i].toFirestore(),
        // Consecutive times keep the default order.
        'createdAt': Timestamp.fromMillisecondsSinceEpoch(base + i),
      });
    }
    batch.set(_user, {'categoriesSeeded': true}, SetOptions(merge: true));
    await batch.commit();
  }
}
