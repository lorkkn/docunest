import 'models/category_item.dart';

/// Access to the signed-in user's document categories.
abstract interface class CategoriesRepository {
  Stream<List<CategoryItem>> watchCategories();

  Future<void> addCategory(CategoryItem category);

  Future<void> updateCategory(CategoryItem category);

  Future<void> deleteCategory(String id);
}
