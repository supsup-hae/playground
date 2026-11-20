import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/recipe_photo_strip.dart';
import 'package:recipe_slot_manager/ui/recipe_photos_plate.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;
  final shadowMinusOne = fieldById['shadow']!.display(-1);

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Recipe recipe(String id, String name, Map<String, double> values) =>
      Recipe(id: id, name: name, values: values, updatedAt: DateTime.utc(2026));

  Future<Loadout> prepare(WidgetTester tester) async {
    final saved = await tester.runAsync(() async {
      await app.library.saveRecipe(
        recipe('night', 'Night', const {
          'filmSimulation': 0x11,
          'highlight': 1.5,
        }),
      );
      await app.library.saveRecipe(recipe('day', 'Day', const {'shadow': -1}));
      return app.library.saveLoadout(
        Loadout(
          id: 'l1',
          name: '야간',
          slots: ['night', null, 'day', null, null, null, null],
          updatedAt: DateTime.utc(2026),
        ),
      );
    });
    return saved!;
  }

  Future<void> pump(
    WidgetTester tester,
    Loadout loadout, {
    Size? size,
    bool photos = false,
  }) => app.pumpPage(
    tester,
    LoadoutEditorPage(
      library: app.library,
      loadout: loadout,
      isNew: false,
      photos: photos ? app.photos() : null,
    ),
    size: size ?? TestApp.largeWindow,
  );

  /// Two photos shot with "Night", one with other settings.
  Future<void> seedPhotos(WidgetTester tester) => tester.runAsync(() async {
    await app.photoStore.saveSource(
      const PhotoSource(
        id: 's1',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        location: '/photos',
      ),
    );
    IndexedPhoto photo(String name, Map<String, double> values) => IndexedPhoto(
      sourceId: 's1',
      file: (id: name, name: name, size: 1, modifiedMs: 1),
      info: PhotoInfo(shotAt: DateTime.utc(2025, 10, 12), recipe: values),
    );
    const night = {'filmSimulation': 0x11 * 1.0, 'highlight': 1.5};
    await app.photoStore.replacePhotos('s1', [
      photo('n1.jpg', night),
      photo('n2.jpg', night),
      photo('x.jpg', const {'filmSimulation': 1}),
    ]);
  });

  group('PHOTOS', () {
    Finder plate() => find.ancestor(
      of: find.text('PHOTOS'),
      matching: find.byType(PlateCard),
    );

    testWidgets('사진 수와 큰 사진·사진 줄을 보이고, 줄에서 고르거나 넘기며, 큰 사진을 누르면 상세', (
      tester,
    ) async {
      final loadout = await prepare(tester);
      await seedPhotos(tester);
      await pump(tester, loadout, photos: true);
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: plate(), matching: find.text('2장')),
        findsOneWidget,
      );
      String shown() =>
          tester.widget<Text>(find.byKey(RecipePhotosPlate.nameKey)).data!;
      final first = shown();

      await tester.tap(find.byTooltip('다음 사진'));
      await tester.pumpAndSettle();
      expect(shown(), isNot(first));
      await tester.tap(
        find
            .descendant(
              of: find.byType(RecipePhotoStrip),
              matching: find.byType(InkWell),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(shown(), first, reason: '줄에서 고르면 큰 사진이 바뀐다');

      await tester.tap(find.byKey(RecipePhotosPlate.viewerKey));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoDetailPage), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget, reason: '그 사진들 안에서 넘긴다');
    });

    testWidgets('다른 슬롯을 봤다가 돌아오면 큰 사진은 그 레시피의 최신 사진부터', (tester) async {
      final loadout = await prepare(tester);
      await seedPhotos(tester);
      await pump(tester, loadout, photos: true);
      await tester.pumpAndSettle();
      String shown() =>
          tester.widget<Text>(find.byKey(RecipePhotosPlate.nameKey)).data!;
      final newest = shown();

      await tester.tap(find.byTooltip('다음 사진'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LoadoutEditorPage.slotKey(3)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LoadoutEditorPage.slotKey(1)));
      await tester.pumpAndSettle();

      expect(shown(), newest);
    });

    testWidgets('그 레시피로 찍은 사진이 없으면 "사진 없음"', (tester) async {
      final loadout = await prepare(tester);
      await seedPhotos(tester);
      await pump(tester, loadout, photos: true);
      await tester.tap(find.byKey(LoadoutEditorPage.slotKey(3)));
      await tester.pumpAndSettle();

      expect(find.text('사진 없음'), findsOneWidget);
      expect(find.byType(RecipePhotoStrip), findsNothing);
    });

    testWidgets('사진 설정이 없으면 판을 보이지 않는다', (tester) async {
      final loadout = await prepare(tester);
      await pump(tester, loadout);

      expect(find.text('PHOTOS'), findsNothing);
    });
  });

  testWidgets('고른 슬롯의 번호, 레시피, FILM·WHITE BALANCE·TONE 값을 보인다', (tester) async {
    final loadout = await prepare(tester);
    await pump(tester, loadout);

    expect(find.text('FILM'), findsOneWidget);
    expect(find.text('WHITE BALANCE'), findsOneWidget);
    expect(find.text('TONE'), findsOneWidget);
    expect(find.text('HIGHLIGHT'), findsOneWidget);
    expect(find.text('+1.5'), findsOneWidget);

    await tester.tap(find.byKey(LoadoutEditorPage.slotKey(3)));
    await tester.pumpAndSettle();

    expect(find.text('C3'), findsWidgets);
    expect(find.text(shadowMinusOne), findsOneWidget, reason: 'Day 의 SHADOW');
    expect(find.text('+1.5'), findsNothing);
  });

  testWidgets('메뉴는 다른 슬롯에 든 레시피의 슬롯 번호를 보이고, 비움도 고를 수 있다', (tester) async {
    final loadout = await prepare(tester);
    await pump(tester, loadout);
    await tester.tap(find.byKey(LoadoutEditorPage.slotKey(2)));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(LoadoutEditorPage.menuKey));
    await tester.pumpAndSettle();
    expect(find.textContaining('C1'), findsWidgets, reason: 'Night 는 C1 에 있다');
    await tester.tap(find.text('Night').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(LoadoutEditorPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비워 둠').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LoadoutEditorPage.slotKey(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LoadoutEditorPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비워 둠').last);
    await tester.pumpAndSettle();

    await TestApp.tapAndWait(tester, find.text('세트 저장'));

    expect(app.library.loadouts.single.slots, [
      null,
      null,
      'day',
      null,
      null,
      null,
      null,
    ]);
    await tester.pumpAndSettle();
  });

  testWidgets('이름을 바꿔 저장한다', (tester) async {
    final loadout = await prepare(tester);
    await pump(tester, loadout);

    await tester.enterText(find.byKey(LoadoutEditorPage.nameKey), '새벽');
    // The shutter strip rises first.
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.text('세트 저장'));

    expect(app.library.loadouts.single.name, '새벽');
    await tester.pumpAndSettle();
  });

  testWidgets('편집하는 동안 지워진 레시피는 비움으로 보이고 저장하지 않는다', (tester) async {
    final loadout = await prepare(tester);
    await pump(tester, loadout);

    await tester.runAsync(() => app.library.deleteRecipe('day'));
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.text('세트 저장'));

    expect(app.library.loadouts.single.slots, [
      'night',
      null,
      null,
      null,
      null,
      null,
      null,
    ]);
    await tester.pumpAndSettle();
  });

  /// Opens the editor as a page over a "열기" button.
  Future<void> open(
    WidgetTester tester,
    Loadout loadout, {
    bool isNew = false,
  }) async {
    await app.pumpPage(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LoadoutEditorPage(
                  library: app.library,
                  loadout: loadout,
                  isNew: isNew,
                ),
              ),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
  }

  testWidgets('저장하지 않은 변경이 있으면 뒤로 가기 전에 묻는다', (tester) async {
    final loadout = await prepare(tester);
    await open(tester, loadout);
    await tester.enterText(find.byKey(LoadoutEditorPage.nameKey), '새벽');
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('저장하지 않은 변경을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byType(LoadoutEditorPage), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(find.byType(LoadoutEditorPage), findsNothing);
    expect(app.library.loadouts.single.name, '야간');
  });

  testWidgets('저장하지 못하면 알리고 편집을 남긴다', (tester) async {
    final loadout = await prepare(tester);
    await open(tester, loadout);
    await tester.enterText(find.byKey(LoadoutEditorPage.nameKey), '새벽');
    await tester.pumpAndSettle();
    // The library folder turns into a file, so writing fails.
    await tester.runAsync(() async {
      await app.library.directory.delete(recursive: true);
      await File(app.library.directory.path).writeAsString('');
    });

    await TestApp.tapAndWait(tester, find.text('세트 저장'));
    await tester.pumpAndSettle();

    expect(find.textContaining('저장하지 못했습니다'), findsOneWidget);
    expect(find.byType(LoadoutEditorPage), findsOneWidget);
    expect(find.text('세트 저장'), findsOneWidget, reason: '다시 누를 수 있다');
  });

  testWidgets('저장 중에 두 번 눌러도 한 번만 닫는다', (tester) async {
    final loadout = await prepare(tester);
    await open(tester, loadout);
    await tester.enterText(find.byKey(LoadoutEditorPage.nameKey), '새벽');
    await tester.pumpAndSettle();

    var writes = 0;
    app.library.addListener(() => writes++);
    await tester.tap(find.text('세트 저장'));
    await tester.tap(find.text('세트 저장'));
    await TestApp.settle(tester);
    await tester.pumpAndSettle();

    expect(writes, 1);
    expect(find.byType(LoadoutEditorPage), findsNothing);
    expect(find.text('열기'), findsOneWidget, reason: '밑의 화면은 남는다');
    expect(app.library.loadouts.single.name, '새벽');
  });

  testWidgets('손대지 않은 새 세트는 묻지 않고 돌아간다', (tester) async {
    await open(
      tester,
      Loadout(
        id: 'new',
        name: '새 세트',
        slots: List.filled(7, null),
        updatedAt: DateTime.utc(2026),
      ),
      isNew: true,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LoadoutEditorPage), findsNothing);
  });

  testWidgets('삭제는 한 번 더 묻고, 지운 뒤 5초 동안 되돌릴 수 있다', (tester) async {
    final loadout = await prepare(tester);
    await app.pumpPage(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LoadoutEditorPage(
                  library: app.library,
                  loadout: loadout,
                  isNew: false,
                ),
              ),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(app.library.loadouts, hasLength(1), reason: '취소하면 그대로');

    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.widgetWithText(FilledButton, '삭제'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(app.library.loadouts, isEmpty);
    expect(find.byType(LoadoutEditorPage), findsNothing);
    expect(find.text('"야간" 삭제함'), findsOneWidget);

    await TestApp.tapAndWait(tester, find.text('되돌리기'));
    expect(app.library.loadouts.single.name, '야간');
  });

  testWidgets('되돌리기는 5초가 지나면 사라진다', (tester) async {
    final loadout = await prepare(tester);
    await app.pumpPage(
      tester,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LoadoutEditorPage(
                  library: app.library,
                  loadout: loadout,
                  isNew: false,
                ),
              ),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.widgetWithText(FilledButton, '삭제'));

    // The timer starts once the snack bar has slid in, so step through time.
    for (var i = 0; i < 7; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();

    expect(find.text('되돌리기'), findsNothing);
    expect(app.library.loadouts, isEmpty);
  });

  testWidgets('휴대폰 폭에서도 넘치지 않고 슬롯을 고를 수 있다', (tester) async {
    final loadout = await prepare(tester);
    await pump(tester, loadout, size: const Size(360, 800));

    await tester.tap(find.byKey(LoadoutEditorPage.slotKey(3)));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text(shadowMinusOne), findsOneWidget);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('목록에서 연 편집은 휴대폰 폭·글자 $scale배에서도 머리가 넘치지 않는다', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final loadout = await prepare(tester);
      await app.pumpPage(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LoadoutEditorPage(
                    library: app.library,
                    loadout: loadout,
                    isNew: false,
                  ),
                ),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
        size: const Size(360, 800),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();

      expect(find.byType(BackTile), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
