import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';

const eterna = 17.0;
const classicNeg = 11.0;

void main() {
  Recipe recipe(
    String name,
    Map<String, double> values, {
    bool deleted = false,
  }) {
    final at = DateTime.utc(2026);
    return Recipe(
      id: name,
      name: name,
      values: values,
      updatedAt: at,
      deletedAt: deleted ? at : null,
    );
  }

  var count = 0;
  IndexedPhoto photo(Map<String, double> values, {DateTime? shotAt}) {
    count++;
    return IndexedPhoto(
      sourceId: 's1',
      file: (id: '$count', name: '$count.jpg', size: 1, modifiedMs: 1),
      info: PhotoInfo(shotAt: shotAt, recipe: values),
    );
  }

  const night = {
    'filmSimulation': eterna,
    'highlight': -1.0,
    'shadow': 1.0,
    'dynamicRange': 400.0,
  };

  group('matchesRecipe', () {
    test('레시피가 정한 값이 모두 같으면 맞고, 하나라도 다르면 아니다', () {
      final r = recipe('밤', {'filmSimulation': eterna, 'highlight': -1});

      expect(matchesRecipe(night, r), isTrue);
      expect(matchesRecipe({...night, 'highlight': 0}, r), isFalse);
      expect(matchesRecipe({'filmSimulation': eterna}, r), isFalse);
    });

    test('다이내믹 레인지는 비교하지 않는다', () {
      final r = recipe('밤', {'filmSimulation': eterna, 'dynamicRange': 200});

      expect(matchesRecipe(night, r), isTrue);
    });

    test('스무스 스킨은 예전에 색인한 사진 값에 없으므로 비교하지 않는다', () {
      final r = recipe('밤', {'filmSimulation': eterna, 'smoothSkin': 2});

      expect(matchesRecipe(night, r), isTrue);
    });

    test('지금 필름 시뮬레이션에서 의미 없는 값과 빈 레시피는 맞지 않는 것으로 본다', () {
      expect(matchesRecipe(night, recipe('빈', {})), isFalse);
      expect(
        matchesRecipe(
          night,
          recipe('색온도만', {'filmSimulation': eterna, 'colorTemperature': 5500}),
        ),
        isTrue,
        reason: '화이트밸런스가 색온도가 아니면 색온도는 적용되지 않는다',
      );
    });
  });

  group('recipeHub', () {
    test('사진마다 정한 값이 가장 많은 레시피 하나에 넣고, 최신순으로 둔다', () {
      final film = recipe('Eterna', {'filmSimulation': eterna});
      final nightRecipe = recipe('밤', {
        'filmSimulation': eterna,
        'highlight': -1,
      });
      final older = photo(night, shotAt: DateTime.utc(2026, 1));
      final newer = photo(night, shotAt: DateTime.utc(2026, 2));
      final plain = photo({'filmSimulation': eterna, 'highlight': 0});

      final hub = recipeHub([older, newer, plain], [film, nightRecipe]);

      expect(hub.recipes.map((u) => u.recipe.name), ['Eterna', '밤']);
      expect(hub.recipes[0].photos, [plain]);
      expect(hub.recipes[1].photos, [newer, older]);
      expect(hub.unnamed, isEmpty);
    });

    test('레시피를 고쳐도 예전 버전 값으로 찍은 사진은 그 레시피에 남는다', () {
      const v1 = {'filmSimulation': eterna, 'highlight': -1.0};
      const v2 = {'filmSimulation': eterna, 'highlight': 1.0};
      final now = recipe('밤', v2);
      final old = photo(night);
      final fresh = photo({...night, 'highlight': 1.0});

      final without = recipeHub([old, fresh], [now]);
      expect(without.recipes.single.photos, [fresh]);
      expect(without.unnamed.single.photos, [old], reason: '지금 값만 보면 빠짐');

      final hub = recipeHub([old, fresh], [now], past: (_) => [v2, v1]);
      expect(hub.recipes.single.photos, containsAll([old, fresh]));
      expect(hub.unnamed, isEmpty);
    });

    test('지금 값으로 맞는 레시피가 있으면 예전 버전으로만 맞는 레시피보다 먼저다', () {
      const old = {'filmSimulation': eterna, 'highlight': -1.0};
      final moved = recipe('옛 밤', {'filmSimulation': eterna, 'highlight': 2});
      final current = recipe('밤', old);

      expect(
        assignRecipe(night, [
          moved,
          current,
        ], past: (r) => [if (r == moved) old]),
        current,
      );
    });

    test('사진이 어느 버전으로 찍혔는지는 맞는 것 중 최신 버전', () {
      const v1 = {'filmSimulation': eterna, 'highlight': -1.0};
      const v2 = {'filmSimulation': eterna, 'highlight': 1.0};

      expect(matchedVersion(night, [v1, v2]), 1);
      expect(matchedVersion({...night, 'highlight': 1.0}, [v1, v2]), 2);
      expect(matchedVersion(night, [v1, v2, v1]), 3, reason: '돌아간 값은 최신 쪽');
      expect(matchedVersion({'filmSimulation': classicNeg}, [v1, v2]), isNull);
    });

    test('맞는 레시피가 없으면 값이 같은 것끼리(DR 제외) 이름 없는 설정으로, 많은 순', () {
      final a = photo(night);
      final b = photo({...night, 'dynamicRange': 100});
      final c = photo({'filmSimulation': classicNeg});

      final hub = recipeHub([a, b, c], []);

      expect(hub.unnamed.map((s) => s.photos.length), [2, 1]);
      expect(hub.unnamed.first.values, {
        'filmSimulation': eterna,
        'highlight': -1.0,
        'shadow': 1.0,
      });
    });

    test('-0 과 0 은 같은 값으로 묶는다', () {
      final hub = recipeHub([
        photo({'filmSimulation': eterna, 'highlight': -0.0}),
        photo({'filmSimulation': eterna, 'highlight': 0.0}),
      ], []);

      expect(hub.unnamed.single.photos, hasLength(2));
    });

    test('레시피 값이 없는 사진, 읽지 못한 사진, 삭제한 레시피는 빠진다', () {
      final hub = recipeHub(
        [
          photo({}),
          const IndexedPhoto(
            sourceId: 's1',
            file: (id: 'x', name: 'x.jpg', size: 1, modifiedMs: 1),
            error: '깨짐',
          ),
          photo(night),
        ],
        [recipe('지운 밤', night, deleted: true)],
      );

      expect(hub.recipes, isEmpty);
      expect(hub.unnamed.single.photos, hasLength(1));
    });

    test('사진 5,000장과 레시피 30개를 맞대는 데 0.5초가 걸리지 않는다', () {
      // 실제 레시피처럼 필드 13개. 하이라이트·섀도로 레시피와 사진을 나눈다.
      Map<String, double> values(int i) => {
        'filmSimulation': [eterna, classicNeg][i % 2],
        'grain': 5,
        'colorChrome': 3,
        'colorChromeFxBlue': 2,
        'whiteBalance': 2,
        'wbShiftRed': 3,
        'wbShiftBlue': -4,
        'highlight': (i % 5 - 2).toDouble(),
        'shadow': (i % 7 - 2).toDouble(),
        'color': 2,
        'sharpness': -1,
        'noiseReduction': -4,
        'clarity': -2,
      };
      final recipes = [for (var i = 0; i < 30; i++) recipe('r$i', values(i))];
      final photos = [
        for (var i = 0; i < 5000; i++)
          photo(values(i * 7), shotAt: DateTime.utc(2026, 1, 1, 0, i)),
      ];
      final watch = Stopwatch()..start();

      final hub = recipeHub(photos, recipes);

      expect(hub.recipes.where((u) => u.photos.isNotEmpty), isNotEmpty);
      expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
    });

    test('사진 5,000장을 레시피 30개 × 버전 20개와 맞대도 0.5초가 걸리지 않는다', () {
      Map<String, double> values(int i) => {
        'filmSimulation': [eterna, classicNeg][i % 2],
        'grain': 5,
        'colorChrome': 3,
        'highlight': (i % 5 - 2).toDouble(),
        'shadow': (i % 7 - 2).toDouble(),
        'color': (i % 9 - 4).toDouble(),
        'sharpness': -1,
        'clarity': -2,
      };
      final recipes = [
        for (var i = 0; i < 30; i++) recipe('r$i', values(i + 1000)),
      ];
      // Versions that never match: every unnamed photo tries all of them.
      final versions = {
        for (final r in recipes)
          r: [
            for (var v = 0; v < 20; v++)
              {...r.values, 'grain': 1.0, 'clarity': (v % 5 - 2).toDouble()},
          ],
      };
      final photos = [
        for (var i = 0; i < 5000; i++)
          photo(values(i * 7), shotAt: DateTime.utc(2026, 1, 1, 0, i)),
      ];
      final watch = Stopwatch()..start();

      recipeHub(photos, recipes, past: (r) => versions[r]!);

      expect(watch.elapsed, lessThan(const Duration(milliseconds: 500)));
    });

    test('사진이 없는 레시피도 빈 목록으로 남는다', () {
      final hub = recipeHub([], [
        recipe('Eterna', {'filmSimulation': eterna}),
      ]);

      expect(hub.recipes.single.photos, isEmpty);
    });
  });
}
