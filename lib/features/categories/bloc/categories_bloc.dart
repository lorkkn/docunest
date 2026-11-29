import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_tones.dart';
import '../../documents/data/documents_repository.dart';
import '../data/categories_repository.dart';
import '../data/models/category_item.dart';

// Events

sealed class CategoriesEvent {
  const CategoriesEvent();
}

final class CategoriesSubscribed extends CategoriesEvent {
  const CategoriesSubscribed();
}

final class CategoryAdded extends CategoriesEvent {
  final String name;
  final String iconKey;

  const CategoryAdded({required this.name, required this.iconKey});
}

final class CategoryUpdated extends CategoriesEvent {
  final CategoryItem category;
  final String name;
  final String iconKey;

  const CategoryUpdated({
    required this.category,
    required this.name,
    required this.iconKey,
  });
}

final class CategoryDeleted extends CategoriesEvent {
  final String id;

  const CategoryDeleted(this.id);
}

// State

enum CategoriesStatus { loading, loaded, failure }

class CategoriesState {
  final CategoriesStatus status;
  final List<CategoryItem> categories;

  /// Error of the last failed operation, shown once as a SnackBar.
  final String? errorMessage;

  const CategoriesState({
    this.status = CategoriesStatus.loading,
    this.categories = const [],
    this.errorMessage,
  });

  CategoryItem? byId(String? id) {
    for (final category in categories) {
      if (category.id == id) return category;
    }
    return null;
  }

  CategoriesState copyWith({
    CategoriesStatus? status,
    List<CategoryItem>? categories,
    String? errorMessage,
  }) {
    return CategoriesState(
      status: status ?? this.status,
      categories: categories ?? this.categories,
      errorMessage: errorMessage,
    );
  }
}

/// Loads categories and handles add / rename / delete (FR 4.1.18–4.1.21).
class CategoriesBloc extends Bloc<CategoriesEvent, CategoriesState> {
  final CategoriesRepository _categories;
  final DocumentsRepository _documents;

  CategoriesBloc({
    required CategoriesRepository categories,
    required DocumentsRepository documents,
  }) : _categories = categories,
       _documents = documents,
       super(const CategoriesState()) {
    on<CategoriesSubscribed>(_onSubscribed);
    on<CategoryAdded>(_onAdded);
    on<CategoryUpdated>(_onUpdated);
    on<CategoryDeleted>(_onDeleted);
  }

  Future<void> _onSubscribed(
    CategoriesSubscribed event,
    Emitter<CategoriesState> emit,
  ) {
    return emit.forEach<List<CategoryItem>>(
      _categories.watchCategories(),
      onData: (categories) => state.copyWith(
        status: CategoriesStatus.loaded,
        categories: categories,
      ),
      onError: (_, _) => state.copyWith(
        status: CategoriesStatus.failure,
        errorMessage: 'Could not load categories.',
      ),
    );
  }

  bool _nameTaken(String name, {String? exceptId}) => state.categories.any(
    (c) => c.id != exceptId && c.name.toLowerCase() == name.toLowerCase(),
  );

  Future<void> _onAdded(
    CategoryAdded event,
    Emitter<CategoriesState> emit,
  ) async {
    final name = event.name.trim();
    if (_nameTaken(name)) {
      emit(state.copyWith(errorMessage: 'Category "$name" already exists.'));
      return;
    }
    final category = CategoryItem(
      id: 'cat-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      description: 'Your custom collection',
      iconKey: event.iconKey,
      toneKey: (AppIcons.defaultTone[event.iconKey] ?? AppTone.mint).name,
    );
    await _guard(emit, () => _categories.addCategory(category));
  }

  Future<void> _onUpdated(
    CategoryUpdated event,
    Emitter<CategoriesState> emit,
  ) async {
    final name = event.name.trim();
    if (_nameTaken(name, exceptId: event.category.id)) {
      emit(state.copyWith(errorMessage: 'Category "$name" already exists.'));
      return;
    }
    // Documents reference the category by id, so renaming updates them all.
    final updated = event.category.copyWith(
      name: name,
      iconKey: event.iconKey,
      toneKey: event.iconKey == event.category.iconKey
          ? event.category.toneKey
          : (AppIcons.defaultTone[event.iconKey] ?? AppTone.mint).name,
    );
    await _guard(emit, () => _categories.updateCategory(updated));
  }

  Future<void> _onDeleted(
    CategoryDeleted event,
    Emitter<CategoriesState> emit,
  ) async {
    await _guard(emit, () async {
      await _documents.clearCategory(event.id); // documents → "No category"
      await _categories.deleteCategory(event.id);
    });
  }

  Future<void> _guard(
    Emitter<CategoriesState> emit,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (_) {
      emit(state.copyWith(errorMessage: 'Could not save the category.'));
    }
  }
}
