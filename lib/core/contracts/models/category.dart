/// A trivia category (for example "General Knowledge", id 9).
class Category {
  const Category({required this.id, required this.name});

  final int id;
  final String name;

  Map<String, Object?> toMap() => {'id': id, 'name': name};

  factory Category.fromMap(Map<String, Object?> map) =>
      Category(id: map['id'] as int, name: map['name'] as String);

  @override
  bool operator ==(Object other) =>
      other is Category && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  @override
  String toString() => 'Category($id, $name)';
}
