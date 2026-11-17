import 'package:recipe_slot_manager/recipe/recipe.dart';

/// One saved version of a recipe. Synced as its own rows; never changed.
final class RecipeVersion {
  RecipeVersion({
    required this.recipeId,
    required this.savedAt,
    required this.name,
    required Map<String, double> values,
  }) : values = Map.unmodifiable(values);

  /// Throws [FormatException] when the shape does not match, or when a
  /// recipe with this name and these values would not load ([Recipe.fromJson]).
  factory RecipeVersion.fromJson(Object? json) {
    if (json case {
      'recipeId': final String recipeId,
      'savedAt': final String savedAt,
      'name': final String name,
      'values': final Map<String, dynamic> values,
    }) {
      // A loaded version can be saved as the recipe, so it obeys its rules.
      final recipe = Recipe.fromJson({
        'id': recipeId,
        'name': name,
        'tags': const <String>[],
        'values': values,
        'updatedAt': savedAt,
      });
      return RecipeVersion(
        recipeId: recipeId,
        savedAt: recipe.updatedAt,
        name: name,
        values: recipe.values,
      );
    }
    throw FormatException('레시피 버전 형식 오류', json);
  }

  final String recipeId;
  final DateTime savedAt;

  /// Same version on every device: recipe id and save time.
  String get key => '$recipeId|${savedAt.toUtc().toIso8601String()}';
  final String name;
  final Map<String, double> values;

  Map<String, Object> toJson() => {
    'recipeId': recipeId,
    'savedAt': savedAt.toUtc().toIso8601String(),
    'name': name,
    'values': values,
  };
}
