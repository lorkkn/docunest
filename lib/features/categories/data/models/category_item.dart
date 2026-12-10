/// A document category (lab 2 spec, "Категорії документів").
/// The document counter is derived from the documents list, not stored.
class CategoryItem {
  final String id;
  final String name;
  final String description;

  /// Key from `AppIcons.category`.
  final String iconKey;

  /// Name of an `AppTone`.
  final String toneKey;

  const CategoryItem({
    required this.id,
    required this.name,
    required this.description,
    required this.iconKey,
    required this.toneKey,
  });

  CategoryItem copyWith({String? name, String? iconKey, String? toneKey}) {
    return CategoryItem(
      id: id,
      name: name ?? this.name,
      description: description,
      iconKey: iconKey ?? this.iconKey,
      toneKey: toneKey ?? this.toneKey,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'iconKey': iconKey,
    'toneKey': toneKey,
  };

  factory CategoryItem.fromJson(Map<String, dynamic> json) => CategoryItem(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    iconKey: json['iconKey'] as String,
    toneKey: json['toneKey'] as String,
  );

  /// Firestore fields of `users/{uid}/categories/{id}` (the id is the doc key).
  Map<String, dynamic> toFirestore() => toJson()..remove('id');

  factory CategoryItem.fromFirestore(String id, Map<String, dynamic> data) =>
      CategoryItem.fromJson({...data, 'id': id});
}
