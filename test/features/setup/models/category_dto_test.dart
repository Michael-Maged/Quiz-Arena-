import 'package:flutter_test/flutter_test.dart';
import 'package:quiz_arena/core/contracts/models/category.dart';
import 'package:quiz_arena/features/setup/models/category_dto.dart';

void main() {
  test('categories JSON → List<Category>', () {
    // The real answer of GET /api_category.php, shortened.
    final json = <String, Object?>{
      'trivia_categories': [
        {'id': 9, 'name': 'General Knowledge'},
        {'id': 17, 'name': 'Science & Nature'},
        {'id': 18, 'name': 'Science: Computers'},
      ],
    };

    final categories = [
      for (final dto in CategoryDto.listFromJson(json)) dto.toCategory(),
    ];

    expect(categories, const [
      Category(id: 9, name: 'General Knowledge'),
      Category(id: 17, name: 'Science & Nature'),
      Category(id: 18, name: 'Science: Computers'),
    ]);
  });

  test('an empty list gives no categories', () {
    expect(CategoryDto.listFromJson({'trivia_categories': <Object?>[]}), isEmpty);
  });
}
