import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';

void main() {
  Map<String, Object?> row({
    String name = 'Night',
    Map<String, Object?> values = const {'highlight': 1},
  }) => {
    'recipeId': 'a' * 32,
    'savedAt': '2026-01-01T00:00:00.000Z',
    'name': name,
    'values': values,
  };

  test('레시피와 같은 규칙에 맞는 버전 행을 읽는다', () {
    final version = RecipeVersion.fromJson(row());

    expect(version.name, 'Night');
    expect(version.values, {'highlight': 1.0});
    expect(version.savedAt, DateTime.utc(2026));
  });

  test('모르는 필드, 범위 밖 값, 너무 긴 이름의 버전 행은 읽지 않는다', () {
    for (final bad in [
      row(values: {'bogus': 1}),
      row(values: {'highlight': 99}),
      row(values: {'highlight': 'x'}),
      row(name: 'x' * 255),
      {...row(), 'recipeId': ''},
    ]) {
      expect(
        () => RecipeVersion.fromJson(bad),
        throwsFormatException,
        reason: '$bad',
      );
    }
  });
}
