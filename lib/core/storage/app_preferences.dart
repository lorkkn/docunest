import 'package:shared_preferences/shared_preferences.dart';

/// Columns the document library can be sorted by.
enum DocumentSortField { name, expiry, updated }

/// Small UI preferences remembered between launches.
class AppPreferences {
  static const _filterKey = 'library_filter';
  static const _sortFieldKey = 'library_sort_field';
  static const _sortAscendingKey = 'library_sort_ascending';

  final SharedPreferences _prefs;

  AppPreferences(this._prefs);

  /// Selected category filter in the library ("all", "none" or a category id).
  String get libraryFilter => _prefs.getString(_filterKey) ?? 'all';

  Future<void> setLibraryFilter(String value) =>
      _prefs.setString(_filterKey, value);

  DocumentSortField get librarySortField {
    final stored = _prefs.getString(_sortFieldKey);
    return DocumentSortField.values.firstWhere(
      (field) => field.name == stored,
      orElse: () => DocumentSortField.expiry,
    );
  }

  bool get librarySortAscending => _prefs.getBool(_sortAscendingKey) ?? true;

  Future<void> setLibrarySort(DocumentSortField field, bool ascending) async {
    await _prefs.setString(_sortFieldKey, field.name);
    await _prefs.setBool(_sortAscendingKey, ascending);
  }
}
