import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A list of JSON-serialisable items kept in SharedPreferences under one key.
///
/// Used by the local repositories until Firestore replaces them in lab 6.
/// Keeps an in-memory copy and broadcasts every change to [watch] listeners.
class LocalCollection<T> {
  final SharedPreferences _prefs;
  final String _key;
  final Map<String, dynamic> Function(T item) _toJson;
  final T Function(Map<String, dynamic> json) _fromJson;
  final List<T> Function() _seed;

  final _controller = StreamController<List<T>>.broadcast();
  List<T>? _items;

  LocalCollection({
    required SharedPreferences prefs,
    required String key,
    required Map<String, dynamic> Function(T item) toJson,
    required T Function(Map<String, dynamic> json) fromJson,
    required List<T> Function() seed,
  }) : _prefs = prefs,
       _key = key,
       _toJson = toJson,
       _fromJson = fromJson,
       _seed = seed;

  /// Current items; seeds and persists starter data on first access.
  Future<List<T>> load() async {
    if (_items != null) return List.unmodifiable(_items!);
    final raw = _prefs.getString(_key);
    if (raw == null) {
      _items = _seed();
      await _persist();
    } else {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _items = decoded
          .map((item) => _fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return List.unmodifiable(_items!);
  }

  /// Emits the current items, then every subsequent change.
  Stream<List<T>> watch() async* {
    yield await load();
    yield* _controller.stream;
  }

  /// Applies [change] to a copy of the items, saves and notifies listeners.
  Future<void> update(List<T> Function(List<T> items) change) async {
    final current = List<T>.of(await load());
    _items = change(current);
    await _persist();
    _controller.add(List.unmodifiable(_items!));
  }

  Future<void> _persist() async {
    final encoded = jsonEncode(_items!.map(_toJson).toList());
    await _prefs.setString(_key, encoded);
  }

  Future<void> dispose() => _controller.close();
}
