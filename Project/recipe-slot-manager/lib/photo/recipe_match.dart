import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';

/// 맞대기에서 비교하지 않는 필드. DR 오토면 장면마다 기록 값이 바뀌고, 스무스 스킨은
/// 해석기가 0x104A 를 읽기 전에 색인한 사진 값에 없다(사진은 크기·수정 시각이 바뀌어야 다시 읽는다).
const _ignored = {'dynamicRange', 'smoothSkin'};

/// The values in [values] that matching compares: not [_ignored], and
/// meaningful for its film simulation and white balance.
Map<String, double> _comparedOf(Map<String, double> values) =>
    _compared[values] ??= {
      for (final MapEntry(:key, :value) in values.entries)
        if (fieldById[key] case final field?
            when !_ignored.contains(key) && isApplicable(field, values))
          key: value,
    };

/// [_comparedOf] per values map: a recipe's values are matched against
/// every photo, and they never change once made.
final _compared = Expando<Map<String, double>>('compared values');

/// Whether photo values [photo] were shot with [values]: every compared value
/// is the same. Values with nothing to compare match no photo.
bool matchesValues(Map<String, double> photo, Map<String, double> values) {
  final compared = _comparedOf(values);
  return compared.isNotEmpty &&
      compared.entries.every((e) => photo[e.key] == e.value);
}

/// 사진 값 [photo] 가 [recipe] 의 지금 값으로 찍은 값인가.
bool matchesRecipe(Map<String, double> photo, Recipe recipe) =>
    matchesValues(photo, recipe.values);

/// A recipe's earlier values, newest first (its saved versions). Photos shot
/// before the recipe was changed still belong to it.
typedef PastValues = Iterable<Map<String, double>> Function(Recipe recipe);

/// Which of [versions] (oldest first) [photo] was shot with: the newest one
/// that matches, numbered from 1. Null when none does.
int? matchedVersion(
  Map<String, double> photo,
  List<Map<String, double>> versions,
) {
  for (var i = versions.length - 1; i >= 0; i--) {
    if (matchesValues(photo, versions[i])) return i + 1;
  }
  return null;
}

/// 레시피 하나와 그 레시피로 찍은 사진(최신순).
typedef RecipeUsage = ({Recipe recipe, List<IndexedPhoto> photos});

/// 보관함 레시피와 맞지 않는 값 묶음. [values] 는 [_ignored] 를 뺀 사진 값.
typedef UnnamedSetting = ({
  Map<String, double> values,
  List<IndexedPhoto> photos,
});

typedef RecipeHub = ({List<RecipeUsage> recipes, List<UnnamedSetting> unnamed});

/// 사진 값 [photo] 를 찍은 레시피: 맞는 레시피 중 비교할 값이 가장 많은 것, 같으면 이름순 앞.
/// 삭제한 레시피는 보지 않는다. No recipe matching with its current values,
/// the earlier values from [past] are tried the same way. 맞는 레시피가 없으면 null.
Recipe? assignRecipe(
  Map<String, double> photo,
  List<Recipe> recipes, {
  PastValues? past,
}) =>
    _best(photo, recipes, (recipe) => [recipe.values]) ??
    (past == null ? null : _best(photo, recipes, past));

Recipe? _best(
  Map<String, double> photo,
  List<Recipe> recipes,
  Iterable<Map<String, double>> Function(Recipe recipe) valuesOf,
) {
  Recipe? best;
  var bestSize = 0;
  for (final recipe in recipes) {
    if (recipe.isDeleted) continue;
    for (final values in valuesOf(recipe)) {
      if (!matchesValues(photo, values)) continue;
      final size = _comparedOf(values).length;
      if (best == null ||
          size > bestSize ||
          (size == bestSize && recipe.name.compareTo(best.name) < 0)) {
        (best, bestSize) = (recipe, size);
      }
      break;
    }
  }
  return best;
}

/// [photos] 를 [recipes] 와 맞댄다(with their [past] values). 사진마다 [assignRecipe] 가 고른 레시피에 넣고, 맞는 레시피가
/// 없으면 [_ignored] 를 뺀 값이 같은 사진끼리 이름 없는 설정으로 묶는다(사진 많은 순). 레시피 값이 없는
/// 사진과 삭제한 레시피는 빠진다.
RecipeHub recipeHub(
  List<IndexedPhoto> photos,
  List<Recipe> recipes, {
  PastValues? past,
}) {
  final live = [
    for (final recipe in recipes)
      if (!recipe.isDeleted) recipe,
  ];
  final byRecipe = {for (final recipe in live) recipe.id: <IndexedPhoto>[]};
  final unnamed = <String, UnnamedSetting>{};
  for (final photo in photos) {
    final values = photo.info?.recipe ?? const {};
    if (values.isEmpty) continue;
    if (assignRecipe(values, live, past: past) case final recipe?) {
      byRecipe[recipe.id]!.add(photo);
      continue;
    }
    final kept = {
      for (final MapEntry(:key, :value) in values.entries)
        // -0.0 을 0.0 으로 맞춰 같은 값이 다른 묶음 키가 되지 않게 한다.
        if (!_ignored.contains(key)) key: value + 0.0,
    };
    final keys = kept.keys.toList()..sort();
    final group = unnamed.putIfAbsent(
      keys.map((k) => '$k=${kept[k]}').join(','),
      () => (values: Map.unmodifiable(kept), photos: <IndexedPhoto>[]),
    );
    group.photos.add(photo);
  }
  return (
    recipes: [
      for (final recipe in live)
        (recipe: recipe, photos: _newestFirst(byRecipe[recipe.id]!)),
    ],
    unnamed: [
      for (final group in unnamed.values)
        (values: group.values, photos: _newestFirst(group.photos)),
    ]..sort((a, b) => b.photos.length.compareTo(a.photos.length)),
  );
}

/// 찍은 시각 최신순. 시각이 없는 사진은 뒤로 간다.
List<IndexedPhoto> _newestFirst(List<IndexedPhoto> photos) => List.unmodifiable(
  <IndexedPhoto>[...photos]..sort(
    (a, b) => switch ((a.info?.shotAt, b.info?.shotAt)) {
      (final x?, final y?) => y.compareTo(x),
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
    },
  ),
);
