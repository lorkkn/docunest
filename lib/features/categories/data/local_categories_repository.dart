import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/local_collection.dart';
import '../../documents/data/seed_data.dart';
import 'categories_repository.dart';
import 'models/category_item.dart';

/// Stores categories as JSON in SharedPreferences, separately for each user.
class LocalCategoriesRepository implements CategoriesRepository {
  final LocalCollection<CategoryItem> _collection;

  LocalCategoriesRepository({
    required SharedPreferences prefs,
    required String userId,
  }) : _collection = LocalCollection<CategoryItem>(
         prefs: prefs,
         key: 'categories_$userId',
         toJson: (item) => item.toJson(),
         fromJson: CategoryItem.fromJson,
         seed: () => List.of(SeedData.categories),
       );

  @override
  Stream<List<CategoryItem>> watchCategories() => _collection.watch();

  @override
  Future<void> addCategory(CategoryItem category) =>
      _collection.update((items) => [...items, category]);

  @override
  Future<void> updateCategory(CategoryItem category) => _collection.update(
    (items) => [
      for (final item in items) item.id == category.id ? category : item,
    ],
  );

  @override
  Future<void> deleteCategory(String id) => _collection.update(
    (items) => items.where((item) => item.id != id).toList(),
  );

  Future<void> dispose() => _collection.dispose();
}
