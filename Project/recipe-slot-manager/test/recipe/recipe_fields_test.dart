import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';

void main() {
  test('필드마다 다이얼에 새길 영문 이름이 있고 서로 다르다', () {
    final names = [for (final field in recipeFields) field.englishLabel];

    expect(names, everyElement(isNotEmpty));
    expect(names.toSet(), hasLength(names.length));
    expect(fieldById['highlight']!.englishLabel, 'Highlight');
  });
}
