import 'package:recipe_slot_manager/recipe/recipe.dart';

/// One saved version of a recipe. Kept on this device only; never synced.
final class RecipeVersion {
  RecipeVersion({
    required this.recipeId,
    required this.savedAt,
    required this.name,
    required Map<String, double> values,
  }) : values = Map.unmodifiable(values);

  /// Throws [FormatException] when the shape does not match.
  factory RecipeVersion.fromJson(Object? json) {
    if (json
        case {
          'recipeId': final String recipeId,
          'savedAt': final String savedAt,
          'name': final String name,
          'values': final Map<String, dynamic> values,
        }
        when values.values.every((v) => v is num)) {
      return RecipeVersion(
        recipeId: recipeId,
        savedAt: parseUtc(savedAt),
        name: name,
        values: {
          for (final MapEntry(:key, :value) in values.entries)
            key: (value as num).toDouble(),
        },
      );
    }
    throw FormatException('레시피 버전 형식 오류', json);
  }

  final String recipeId;
  final DateTime savedAt;
  final String name;
  final Map<String, double> values;

  Map<String, Object> toJson() => {
    'recipeId': recipeId,
    'savedAt': savedAt.toUtc().toIso8601String(),
    'name': name,
    'values': values,
  };
}
