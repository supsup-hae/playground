import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/recipe_color_picker.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<void> save(
    WidgetTester tester,
    String name,
    Map<String, double> values,
  ) => tester.runAsync(
    () => app.library.saveRecipe(
      Recipe(
        id: 'r',
        name: name,
        values: values,
        updatedAt: DateTime.utc(2026),
      ),
    ),
  );

  Future<void> seed(WidgetTester tester) async {
    await save(tester, 'Night', const {'highlight': 1});
    await save(tester, 'Night', const {'highlight': -1});
    await save(tester, 'Night 2', const {'highlight': -1, 'shadow': 2});
  }

  Future<void> open(
    WidgetTester tester, {
    bool isNew = false,
    Size size = TestApp.largeWindow,
  }) async {
    await app.pumpPage(
      tester,
      size: size,
      Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => RecipeEditorPage(
                  library: app.library,
                  recipe:
                      app.library.recipeById('r') ??
                      Recipe(
                        id: 'r',
                        name: 'New',
                        values: const {},
                        updatedAt: DateTime.utc(2026),
                      ),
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

  String shown(String id, double v) => fieldById[id]!.display(v);

  testWidgets('버전은 최근 것이 위이고, 줄마다 앞 버전과 달라진 값을 보인다', (tester) async {
    await seed(tester);
    await open(tester);

    final rows = ['v3', 'v2', 'v1'];
    await tester.ensureVisible(find.text('v1'));
    await tester.pumpAndSettle();
    // The header shows the current version too; the list comes after it.
    final tops = [
      for (final v in rows) tester.getTopLeft(find.text(v).last).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('NAME   Night → Night 2'), findsOneWidget);
    expect(find.text('+1'), findsOneWidget, reason: 'v3 은 이름과 SHADOW');
    expect(
      find.text(
        'HIGHLIGHT   ${shown('highlight', 1)} → ${shown('highlight', -1)}',
      ),
      findsOneWidget,
    );
  });

  testWidgets('이전 버전을 고르면 그 값이 올라오고, 저장하면 새 버전이 된다', (tester) async {
    await seed(tester);
    await open(tester);
    expect(find.text('저장'), findsNothing, reason: '고친 것이 없으면 촬영 단추가 없다');

    await tester.ensureVisible(find.text('v1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('v1'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TextField>(
            find.descendant(
              of: find.byKey(const ValueKey('recipe-name')),
              matching: find.byType(TextField),
            ),
          )
          .controller!
          .text,
      'Night',
    );
    await TestApp.tapAndWait(tester, find.text('v4 저장'));

    final saved = app.library.recipeById('r')!;
    expect(saved.name, 'Night');
    expect(saved.values, {'highlight': 1});
    expect(app.library.versionsOf('r'), hasLength(4));
  });

  testWidgets('삭제는 한 번 더 묻고, 지운 뒤 되돌릴 수 있다', (tester) async {
    await seed(tester);
    await open(tester);

    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await TestApp.tapAndWait(tester, find.widgetWithText(FilledButton, '삭제'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(app.library.recipes, isEmpty);
    expect(find.byType(RecipeEditorPage), findsNothing);
    await TestApp.tapAndWait(tester, find.text('되돌리기'));
    expect(app.library.recipes.single.name, 'Night 2');
  });

  testWidgets('새 레시피에는 버전 목록이 없다', (tester) async {
    await open(tester, isNew: true);

    expect(find.text('VERSIONS'), findsNothing);
    expect(find.text('저장'), findsOneWidget);
  });

  testWidgets('값을 바꾸면 머리에 바뀐 값 칩이 보이고, 판에서 그 줄이 실버가 된다', (tester) async {
    await seed(tester);
    await open(tester);

    // The mode list beside TONE scrolls.
    await tester.ensureVisible(find.text('DAYLIGHT'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DAYLIGHT'));
    await tester.pumpAndSettle();

    expect(find.textContaining('WHITE BALANCE'), findsWidgets);
    expect(find.text('v4 저장'), findsOneWidget);
  });

  testWidgets('저장하지 않은 변경이 있으면 뒤로 가기 전에 묻는다', (tester) async {
    await seed(tester);
    await open(tester);
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('저장하지 않은 변경을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byType(RecipeEditorPage), findsOneWidget);

    await tester.tap(find.byTooltip('레시피 목록으로'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(find.byType(RecipeEditorPage), findsNothing);
    expect(app.library.recipeById('r')!.name, 'Night 2');
  });

  testWidgets('태그만 고쳐도 촬영 단추가 뜨고, 저장하면 태그가 바뀐다', (tester) async {
    await seed(tester);
    await open(tester);
    expect(find.byKey(ShutterBar.buttonKey), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('recipe-tags')), '#밤');
    await tester.pumpAndSettle();
    expect(find.byKey(ShutterBar.buttonKey), findsOneWidget);

    await TestApp.tapAndWait(tester, find.byKey(ShutterBar.buttonKey));
    expect(app.library.recipeById('r')!.tags, ['밤']);
  });

  group('대표 색(P1)', () {
    testWidgets('이름 옆 점은 처음엔 필름 색이고, 넓은 창에서 누르면 그 옆에 색 고르기 판', (tester) async {
      await save(tester, 'Night', const {'filmSimulation': 0x10});
      await open(tester);

      final dot = find.byKey(RecipeColorDot.dotKey);
      expect(
        tester.widget<RecipeColorDot>(find.byType(RecipeColorDot)).shown,
        const Color(0xFF3E8A8A),
      );
      await tester.tap(dot);
      await tester.pumpAndSettle();

      final picker = tester.getRect(find.byType(RecipeColorPicker));
      expect(picker.top, greaterThan(tester.getRect(dot).bottom));
      expect(
        picker.top,
        greaterThan(
          tester.getRect(find.byKey(const ValueKey('recipe-name'))).bottom,
        ),
        reason: '이름을 가리지 않는다',
      );
      expect(find.text('대표 색 · Night'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(RecipeColorPicker.hexKey))
            .controller!
            .text,
        '3E8A8A',
      );
    });

    testWidgets('HEX 를 넣으면 점과 세트 통 미리보기가 바뀌고, 저장하면 레시피에 남는다', (tester) async {
      await save(tester, 'Night', const {'filmSimulation': 0x10});
      await tester.runAsync(
        () => app.library.saveLoadout(
          Loadout(
            id: 'l',
            name: '밤',
            slots: ['r', null, null, null, null, null, null],
            updatedAt: DateTime.utc(2026),
          ),
        ),
      );
      await open(tester);
      await tester.tap(find.byKey(RecipeColorDot.dotKey));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(RecipeColorPicker.hexKey), 'C8553D');
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilmCanister>(find.byType(FilmCanister)).colors.first,
        const Color(0xFFC8553D),
      );
      await tester.tap(find.byTooltip('닫기').last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<RecipeColorDot>(find.byType(RecipeColorDot)).color,
        0xC8553D,
      );
      expect(find.byKey(ShutterBar.buttonKey), findsOneWidget, reason: '저장할 것');

      await TestApp.tapAndWait(tester, find.byKey(ShutterBar.buttonKey));
      expect(app.library.recipeById('r')!.color, 0xC8553D);
      expect(
        app.library.versionsOf('r'),
        hasLength(1),
        reason: '색만 바꾸면 버전은 그대로',
      );
    });

    testWidgets('색조 막대를 누르면 색조가 바뀌고, 기본값은 필름 색으로 돌린다', (tester) async {
      await save(tester, 'Night', const {'filmSimulation': 0x10});
      await open(tester);
      await tester.tap(find.byKey(RecipeColorDot.dotKey));
      await tester.pumpAndSettle();

      final hue = tester.getRect(find.byKey(RecipeColorPicker.hueKey));
      await tester.tapAt(Offset(hue.left + 1, hue.center.dy));
      await tester.pumpAndSettle();
      final red = tester
          .widget<RecipeColorDot>(find.byType(RecipeColorDot))
          .color!;
      expect(HSVColor.fromColor(Color(0xFF000000 | red)).hue, lessThan(5));

      await tester.tap(find.text('기본값'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<RecipeColorDot>(find.byType(RecipeColorDot)).color,
        isNull,
      );
      expect(find.byKey(ShutterBar.buttonKey), findsNothing, reason: '처음과 같음');
    });

    testWidgets('넓지만 낮은 창에서도 판이 열린다', (tester) async {
      await save(tester, 'Night', const {'filmSimulation': 0x10});
      await open(tester, size: const Size(900, 450));
      await tester.tap(find.byKey(RecipeColorDot.dotKey));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(RecipeColorPicker), findsOneWidget);
    });

    testWidgets('휴대폰에서는 아래에서 올라오는 판으로 연다', (tester) async {
      await save(tester, 'Night', const {'filmSimulation': 0x10});
      await open(tester, size: const Size(412, 900));
      await tester.tap(find.byKey(RecipeColorDot.dotKey));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsOneWidget);
      expect(
        tester.widget<BottomSheet>(find.byType(BottomSheet)).enableDrag,
        isFalse,
        reason: '네모·막대를 끌어도 판이 끌려 내려가지 않는다',
      );
      expect(tester.getSize(find.byType(RecipeColorPicker)).width, 412);
    });
  });

  testWidgets('저장하지 못하면 알리고 편집을 남긴다', (tester) async {
    await seed(tester);
    await open(tester);
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.pumpAndSettle();
    // The library folder turns into a file, so writing fails.
    await tester.runAsync(() async {
      await app.library.directory.delete(recursive: true);
      await File(app.library.directory.path).writeAsString('');
    });

    await TestApp.tapAndWait(tester, find.byKey(ShutterBar.buttonKey));
    await tester.pumpAndSettle();

    expect(find.textContaining('저장하지 못했습니다'), findsOneWidget);
    expect(find.byType(RecipeEditorPage), findsOneWidget);
    expect(find.text('v4 저장'), findsWidgets, reason: '다시 누를 수 있다');
  });

  testWidgets('저장 중에 두 번 눌러도 한 번만 저장하고 한 번만 닫는다', (tester) async {
    await seed(tester);
    await open(tester);
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.pumpAndSettle();

    var writes = 0;
    app.library.addListener(() => writes++);
    await tester.tap(find.byKey(ShutterBar.buttonKey));
    await tester.tap(find.byKey(ShutterBar.buttonKey));
    await TestApp.settle(tester);
    await tester.pumpAndSettle();

    expect(writes, 1);
    expect(find.byType(RecipeEditorPage), findsNothing);
    expect(find.text('열기'), findsOneWidget, reason: '밑의 화면은 남는다');
    expect(app.library.versionsOf('r'), hasLength(4));
  });

  testWidgets('고친 것이 없으면 묻지 않고 돌아간다', (tester) async {
    await seed(tester);
    await open(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(RecipeEditorPage), findsNothing);
  });

  testWidgets('다이얼 가운데 단추로 값을 비워 카메라 설정을 쓴다', (tester) async {
    final semantics = tester.ensureSemantics();
    await seed(tester);
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('row-shadow')));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('초기값으로')).first);
    await tester.pumpAndSettle();
    semantics.dispose();
    await TestApp.tapAndWait(tester, find.text('v4 저장'));

    expect(app.library.recipeById('r')!.values, {'highlight': -1});
  });

  testWidgets('고른 선택지를 다시 누르면 선택이 풀려 카메라 설정을 쓴다', (tester) async {
    await seed(tester);
    await open(tester);

    await tester.tap(find.byKey(const ValueKey('row-grain')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('WEAK, SMALL').last);
    await tester.pumpAndSettle();
    expect(find.text('v4 저장'), findsOneWidget);

    await tester.tap(find.text('WEAK, SMALL').last);
    await tester.pumpAndSettle();
    expect(find.text('v4 저장'), findsNothing, reason: '고르기 전과 같아졌다');
    expect(find.text('비우기'), findsNothing);
  });

  testWidgets('휴대폰: 아래쪽 줄을 누르면 편집 창이 화면 안으로 올라오고, 위 줄로 바꿔도 누른 줄이 튀지 않는다', (
    tester,
  ) async {
    await app.pumpPage(
      tester,
      size: const Size(412, 900),
      RecipeEditorPage(
        library: app.library,
        recipe: Recipe(
          id: 'r',
          name: 'N',
          values: const {},
          updatedAt: DateTime.utc(2026),
        ),
        isNew: true,
      ),
    );
    await tester.pumpAndSettle();
    final position = tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .firstWhere((s) => s.position.axis == Axis.vertical)
        .position;
    Finder row(String id) => find.byKey(ValueKey('row-$id'));

    // The clarity row low on the screen.
    position.jumpTo(
      position.pixels + tester.getTopLeft(row('clarity')).dy - 690,
    );
    await tester.pumpAndSettle();
    await tester.tap(row('clarity'));
    await tester.pump();
    expect(tester.getTopLeft(row('clarity')).dy, 690, reason: '누른 줄은 제자리');
    await tester.pumpAndSettle();
    final editor = find.byKey(const ValueKey('editor-clarity'));
    expect(tester.getBottomLeft(editor).dy, lessThanOrEqualTo(900));

    final highlight = tester.getTopLeft(row('highlight')).dy;
    await tester.tap(row('highlight'));
    await tester.pump();
    expect(
      tester.getTopLeft(row('highlight')).dy,
      highlight,
      reason: '아래 창이 한꺼번에 닫혀 목록 끝이 당겨지지 않는다',
    );
    await tester.pumpAndSettle();
  });
}
