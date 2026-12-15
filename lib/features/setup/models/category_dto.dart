import '../../../core/contracts/models/category.dart';

/// One category as the Open Trivia DB sends it (DTO = Data Transfer Object).
///
/// `GET /api_category.php` returns:
/// `{"trivia_categories": [{"id": 9, "name": "General Knowledge"}, ...]}`.
/// Category names are plain text: this endpoint has no base64 option.
class CategoryDto {
  const CategoryDto({required this.id, required this.name});

  /// Reads one item of the `trivia_categories` list.
  factory CategoryDto.fromJson(Map<String, Object?> json) =>
      CategoryDto(id: json['id'] as int, name: json['name'] as String);

  /// Reads the whole answer of `/api_category.php`.
  static List<CategoryDto> listFromJson(Map<String, Object?> json) {
    final items = json['trivia_categories'] as List<Object?>;
    return [
      for (final item in items) CategoryDto.fromJson(item as Map<String, Object?>),
    ];
  }

  final int id;
  final String name;

  /// The shared model the rest of the app uses.
  Category toCategory() => Category(id: id, name: name);
}
