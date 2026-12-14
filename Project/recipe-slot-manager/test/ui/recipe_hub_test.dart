import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/photos_page.dart';
import 'package:recipe_slot_manager/ui/recipe_photo_strip.dart';
import 'package:recipe_slot_manager/ui/recipe_photos_plate.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  const shibuya = (latitude: 35.6587, longitude: 139.7005);

  IndexedPhoto photo(
    String name,
    Map<String, double> values, {
    DateTime? shotAt,
    GeoPoint? location,
  }) => IndexedPhoto(
    sourceId: 's1',
    file: (id: name, name: name, size: 1, modifiedMs: 1),
    info: PhotoInfo(shotAt: shotAt, location: location, recipe: values),
  );

  // 필름 시뮬레이션 0x10 은 ETERNA/CINEMA, 0x11 은 CLASSIC Neg.
  const night = {'filmSimulation': 16.0, 'highlight': -1.0, 'shadow': 1.0};
  const day = {'filmSimulation': 17.0, 'color': 2.0};

  Future<void> seed(WidgetTester tester) => tester.runAsync(() async {
    await app.library.saveRecipe(
      Recipe(
        id: 'night',
        name: '도쿄 밤',
        values: {...night, 'dynamicRange': 400},
        updatedAt: DateTime.utc(2026),
      ),
    );
    await app.library.saveRecipe(
      Recipe(
        id: 'empty',
        name: '아직 안 찍은 레시피',
        values: const {'filmSimulation': 1, 'color': -4},
        updatedAt: DateTime.utc(2026),
      ),
    );
    await app.photoStore.saveSource(
      const PhotoSource(
        id: 's1',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        location: '/photos',
      ),
    );
    await app.photoStore.replacePhotos('s1', [
      photo(
        'a.jpg',
        {...night, 'dynamicRange': 200},
        shotAt: DateTime.utc(2025, 10, 12),
        location: shibuya,
      ),
      photo('b.jpg', night, shotAt: DateTime.utc(2025, 10, 13)),
      photo('c.jpg', day),
      photo('d.jpg', day),
      photo('e.jpg', const {}),
    ]);
    await app.placeStore.save(
      placeKey(shibuya),
      const Place(country: '일본', admin: '도쿄도', locality: '시부야구'),
    );
  });

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<void> pumpHub(
    WidgetTester tester, {
    Size size = TestApp.largeWindow,
  }) async {
    await seed(tester);
    await app.pumpShell(tester, size: size);
    await tester.pumpAndSettle();
    // Film groups start closed; on a wide window the shown recipe's opens.
    for (final (group, recipe) in [
      ('PROVIA', '아직 안 찍은 레시피'),
      ('ETERNA', '도쿄 밤'),
    ]) {
      if (find.text(recipe).evaluate().isNotEmpty) continue;
      await tester.ensureVisible(find.text(group));
      await tester.pumpAndSettle();
      await tester.tap(find.text(group));
      await tester.pumpAndSettle();
    }
  }

  /// Taps the recipe in the list (it comes before the editor, which may
  /// already show the same name).
  Future<void> pick(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.text(name).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(name).first);
    await tester.pumpAndSettle();
  }

  testWidgets('고른 레시피의 PHOTOS 판에 사진 수·큰 사진과 장소·사진 줄을 보인다', (tester) async {
    await pumpHub(tester);

    await pick(tester, '아직 안 찍은 레시피');
    expect(find.text('사진 없음'), findsOneWidget);
    // Photos are indexed here, so no folder to pick is offered (N2).
    expect(find.text('사진 폴더 고르기'), findsNothing);

    await pick(tester, '도쿄 밤');
    expect(find.text('2장'), findsOneWidget);
    expect(find.byType(RecipePhotoStrip), findsOneWidget);
    // The newest photo (b.jpg) has no place; step to a.jpg, shot in Shibuya.
    await tester.ensureVisible(find.byTooltip('다음 사진'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('다음 사진'));
    await tester.pumpAndSettle();
    expect(find.textContaining('시부야구'), findsOneWidget);
  });

  testWidgets('큰 사진을 누르면 사진 상세', (tester) async {
    await pumpHub(tester);
    await pick(tester, '도쿄 밤');

    final viewer = find.byKey(RecipePhotosPlate.viewerKey);
    await tester.ensureVisible(viewer);
    await tester.pumpAndSettle();
    await tester.tap(viewer);
    await tester.pumpAndSettle();

    expect(find.byType(PhotoDetailPage), findsOneWidget);
    expect(find.text('b.jpg'), findsOneWidget, reason: '최신 사진이 앞');
  });

  testWidgets('"모두 보기" 는 사진 탭으로 가서 그 레시피로 거른다', (tester) async {
    await pumpHub(tester);
    await pick(tester, '도쿄 밤');

    await tester.ensureVisible(find.byTooltip('사진 모두 보기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('사진 모두 보기'));
    await tester.pumpAndSettle();

    expect(find.byType(PhotosPage), findsOneWidget);
    expect(app.photoFilter.value.recipes, {'night'});
    expect(find.text('2장'), findsOneWidget);
  });

  testWidgets('보관함에 없는 설정은 이름 없는 설정으로, "레시피로 저장" 은 그 값으로 편집을 연다', (
    tester,
  ) async {
    await pumpHub(tester);

    expect(find.text('이름 없는 설정'), findsOneWidget);
    expect(find.textContaining('사진 2장'), findsOneWidget);
    await tester.ensureVisible(find.byTooltip('레시피로 저장'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('레시피로 저장'));
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.text('저장'));

    final saved = app.library.recipes.firstWhere(
      (r) => r.name == 'CLASSIC Neg.',
    );
    expect(saved.values, day);
  });

  for (final size in [
    const Size(360, 780),
    const Size(411, 914),
    const Size(915, 412),
  ]) {
    testWidgets('휴대폰 크기 $size 에서 허브가 넘치지 않는다', (tester) async {
      await pumpHub(tester, size: size);

      expect(tester.takeException(), isNull);
    });
  }
}
