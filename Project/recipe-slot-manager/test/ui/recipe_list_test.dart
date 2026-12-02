import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/recipe_list_page.dart';
import 'package:recipe_slot_manager/ui/recipe_view_pane.dart';
import 'package:recipe_slot_manager/ui/settings_plates.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  Future<void> save(
    WidgetTester tester,
    String id,
    String name,
    Map<String, double> values, {
    List<String> tags = const [],
  }) => tester.runAsync(
    () => app.library.saveRecipe(
      Recipe(
        id: id,
        name: name,
        values: values,
        tags: tags,
        updatedAt: DateTime.utc(2026),
      ),
    ),
  );

  Future<void> seed(WidgetTester tester) async {
    await save(
      tester,
      'v',
      'Velvia Walk',
      const {'filmSimulation': 0x02},
      tags: ['밤'],
    );
    await save(
      tester,
      'p',
      'Provia Day',
      const {'filmSimulation': 0x01},
      tags: ['낮', '밤'],
    );
    await save(
      tester,
      'a',
      'Acros Street',
      const {'filmSimulation': 0x0D},
      tags: ['흑백'],
    );
    await save(tester, 'n', 'Keep Film', const {'highlight': 1});
  }

  /// List-only width unless [size] is wide enough for list and editor.
  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(700, 1400),
  }) async {
    await app.pumpPage(
      tester,
      size: size,
      Scaffold(
        body: RecipeListPage(
          library: app.library,
          session: app.session,
          photos: app.photos(),
          onShowPhotos: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  double top(WidgetTester tester, String text) =>
      tester.getTopLeft(find.text(text)).dy;

  testWidgets('레시피가 없으면 "레시피 없음"과 새 레시피 단추', (tester) async {
    await pump(tester);

    expect(find.text('레시피 없음'), findsOneWidget);
    expect(find.byType(SlotDots), findsNothing);
    expect(find.widgetWithText(FilledButton, '새 레시피'), findsOneWidget);
    // R3: centred in the list's room, the icon struck through in red.
    final area = tester.getRect(find.byType(EmptyArea));
    final label = tester.getCenter(find.text('레시피 없음'));
    expect(label.dx, closeTo(area.center.dx, 1));
    expect(label.dy, greaterThan(area.top + area.height / 3));
    expect(
      find.descendant(
        of: find.byType(EmptyState),
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter is NoneSlash,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('필름 묶음은 카메라 메뉴 순서로 접혀 있고, 머리를 누르면 편다', (tester) async {
    await seed(tester);
    await pump(tester);

    final heads = ['PROVIA', 'VELVIA', 'ACROS', '필름 지정 안 함'];
    for (final head in heads) {
      expect(find.text(head), findsOneWidget);
    }
    final tops = [for (final head in heads) top(tester, head)];
    expect(tops, [...tops]..sort());
    expect(find.text('Acros Street'), findsNothing);

    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();
    expect(find.text('Acros Street'), findsOneWidget);

    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();
    expect(find.text('Acros Street'), findsNothing);
  });

  testWidgets('찾기는 이름·필름·태그에서 찾고, 걸린 묶음은 펼친다', (tester) async {
    await seed(tester);
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'acros');
    await tester.pumpAndSettle();
    expect(find.text('Acros Street'), findsOneWidget);
    expect(find.text('PROVIA'), findsNothing);

    await tester.enterText(find.byType(TextField), '낮');
    await tester.pumpAndSettle();
    expect(find.text('Provia Day'), findsOneWidget);
    expect(find.text('Velvia Walk'), findsNothing);

    await tester.enterText(find.byType(TextField), 'velvia');
    await tester.pumpAndSettle();
    expect(find.text('Velvia Walk'), findsOneWidget);
  });

  testWidgets('태그는 많이 쓴 순서이고, 고른 태그를 모두 가진 레시피만 남긴다', (tester) async {
    await seed(tester);
    await pump(tester);

    final chips = ['#밤', '#낮', '#흑백'];
    final lefts = [
      for (final chip in chips) tester.getTopLeft(find.text(chip)).dx,
    ];
    expect(lefts, [...lefts]..sort());

    await tester.tap(find.text('#밤'));
    await tester.pumpAndSettle();
    expect(find.text('Velvia Walk'), findsOneWidget);
    expect(find.text('Provia Day'), findsOneWidget);

    await tester.tap(find.text('#낮'));
    await tester.pumpAndSettle();
    expect(find.text('Velvia Walk'), findsNothing);
    expect(find.text('Provia Day'), findsOneWidget);
  });

  testWidgets('메뉴에 없는 필름 값의 레시피도 묶음에 남는다', (tester) async {
    await save(tester, 'x', 'Future Film', const {'filmSimulation': 0x7F});
    await pump(tester);

    await tester.tap(find.text('?'));
    await tester.pumpAndSettle();
    expect(find.text('Future Film'), findsOneWidget);
  });

  testWidgets('찾는 중에는 묶음 머리를 눌러도 접히지 않는다', (tester) async {
    await seed(tester);
    await pump(tester);

    await tester.enterText(find.byType(TextField), 'acros');
    await tester.pumpAndSettle();
    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();
    expect(find.text('Acros Street'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(find.text('Acros Street'), findsNothing, reason: '접힌 상태 그대로');
  });

  testWidgets('고른 태그를 가진 레시피를 모두 지우면 그 태그로 거르지 않는다', (tester) async {
    await seed(tester);
    await pump(tester);

    await tester.tap(find.text('#흑백'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => app.library.deleteRecipe('a'));
    await tester.pumpAndSettle();

    expect(find.text('#흑백'), findsNothing);
    expect(find.text('PROVIA'), findsOneWidget);
  });

  testWidgets('카메라에서 읽은 슬롯과 같은 레시피는 맨 위 CAMERA 묶음에 슬롯 번호와 함께 펼쳐 둔다', (
    tester,
  ) async {
    await seed(tester);
    late String name;
    await tester.runAsync(() async {
      await app.session.connect();
      final camera = await app.session.readSlots();
      name = camera[1].name;
      await app.library.saveRecipe(
        Recipe(
          id: 'c2',
          name: name,
          values: decodeSlot(camera[1]),
          updatedAt: DateTime.utc(2026),
        ),
      );
    });
    await pump(tester);

    expect(find.text('CAMERA'), findsOneWidget);
    expect(top(tester, 'CAMERA'), lessThan(top(tester, 'PROVIA')));
    expect(find.text(name), findsOneWidget);
    expect(find.text('C2'), findsOneWidget);
  });

  testWidgets('레시피 줄에 버전 수와 태그를 보인다', (tester) async {
    await seed(tester);
    await save(
      tester,
      'p',
      'Provia Day',
      const {'filmSimulation': 0x01, 'color': 2},
      tags: ['낮', '밤'],
    );
    await pump(tester);

    await tester.tap(find.text('PROVIA'));
    await tester.pumpAndSettle();

    expect(find.text('v2   #낮 #밤'), findsOneWidget);
  });

  String nameInEditor(WidgetTester tester) => tester
      .widget<TextField>(
        find.descendant(
          of: find.byKey(const ValueKey('recipe-name')),
          matching: find.byType(TextField),
        ),
      )
      .controller!
      .text;

  /// The recipe shown beside the list (not in the editor).
  String shownName(WidgetTester tester) =>
      tester.widget<RecipeViewPane>(find.byType(RecipeViewPane)).recipe.name;

  Future<void> startEditing(WidgetTester tester) async {
    await tester.tap(find.byKey(RecipeViewPane.editKey));
    await tester.pumpAndSettle();
  }

  testWidgets('넓은 화면은 목록 옆에 고른 레시피를 보이고, 수정을 눌러야 편집한다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));

    expect(find.text('레시피'), findsOneWidget, reason: '화면 제목');
    expect(find.byType(RecipeViewPane), findsOneWidget);
    expect(find.byType(SettingsPlates), findsNothing, reason: '열면 보기');
    expect(find.byKey(const ValueKey('view-plate-FILM')), findsOneWidget);

    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acros Street'));
    await tester.pumpAndSettle();
    expect(shownName(tester), 'Acros Street');
    expect(find.byType(SettingsPlates), findsNothing);

    await startEditing(tester);
    expect(nameInEditor(tester), 'Acros Street');
    expect(find.text('수정 중'), findsNWidgets(2), reason: '막대와 그 줄');
    expect(find.byType(RecipeEditorPage), findsNothing);

    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPlates), findsNothing);
    expect(shownName(tester), 'Acros Street');
  });

  testWidgets('넓은 화면의 새 레시피는 옆에서 바로 편집하고, 저장하면 그 레시피를 보인다', (tester) async {
    await pump(tester, size: const Size(1280, 1000));

    await tester.tap(find.byTooltip('새 레시피'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPlates), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'Fresh');
    await TestApp.tapAndWait(tester, find.text('저장'));
    await tester.pumpAndSettle();

    expect(app.library.recipes.single.name, 'Fresh');
    expect(shownName(tester), 'Fresh');
    expect(find.text('저장 전'), findsNothing);
    expect(find.text('v1'), findsWidgets);
  });

  testWidgets('넓은 화면의 새 레시피를 취소하면 보던 레시피로 돌아간다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));
    final before = shownName(tester);

    await tester.tap(find.byTooltip('새 레시피'));
    await tester.pumpAndSettle();
    expect(find.text('저장 전'), findsOneWidget, reason: '목록 맨 위의 줄');
    expect(find.text('수정 중'), findsNWidgets(2), reason: '막대와 그 줄');
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();

    expect(shownName(tester), before);
    expect(find.text('저장 전'), findsNothing);
    expect(app.library.recipes, hasLength(4));
  });

  testWidgets('넓은 화면은 처음 보이는 레시피의 묶음을 열어 그 줄을 보이고, 접으면 머리에 이름이 남는다', (
    tester,
  ) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));

    // No camera: every film group starts closed, but the shown one opens.
    final shown = shownName(tester);
    expect(shown, 'Provia Day');
    expect(find.text(shown), findsNWidgets(2), reason: '목록 줄과 보기 머리');
    expect(find.text('Velvia Walk'), findsNothing, reason: '다른 묶음은 닫힘');
    expect(find.byKey(const ValueKey('group-mark')), findsNothing);

    await tester.tap(find.text('PROVIA'));
    await tester.pumpAndSettle();
    final mark = find.byKey(const ValueKey('group-mark'));
    expect(mark, findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('group-mark-name'))).data,
      'Provia Day',
    );

    // Closed by hand: it stays closed while the same recipe is shown.
    await tester.enterText(find.byType(TextField).first, 'x');
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pumpAndSettle();
    expect(mark, findsOneWidget);
  });

  testWidgets('넓은 화면은 저장한 레시피의 묶음이 닫혀 있으면 열어 그 줄로 간다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));

    await tester.tap(find.byTooltip('새 레시피'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'Mono');
    await TestApp.tapAndWait(tester, find.text('저장'));
    await tester.pumpAndSettle();

    // No film: the "필름 지정 안 함" group, closed until now, opens.
    expect(shownName(tester), 'Mono');
    expect(find.text('Mono'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('넓은 화면은 긴 목록 아래쪽 묶음의 레시피를 저장하면 그 줄까지 내린다', (tester) async {
    for (var i = 0; i < 30; i++) {
      await save(tester, 'p$i', 'Provia $i', const {'filmSimulation': 0x01});
    }
    await pump(tester, size: const Size(1280, 800));

    await tester.tap(find.byTooltip('새 레시피'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'Last');
    await TestApp.tapAndWait(tester, find.text('저장'));
    await tester.pumpAndSettle();

    final row = find.text('Last').first;
    expect(row, findsOneWidget);
    final list = tester.getRect(find.byType(ListView).first);
    expect(list.contains(tester.getCenter(row)), isTrue, reason: '그 줄이 보인다');
  });

  testWidgets('좁은 화면은 레시피를 누르면 그 자리에서 값을 펼쳐 보이고, 수정으로 편집 화면에 간다', (
    tester,
  ) async {
    await seed(tester);
    await pump(tester, size: const Size(412, 900));

    expect(find.byType(SettingsPlates), findsNothing);
    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Acros Street'));
    await tester.pumpAndSettle();

    // Opened in place: the values at a glance, not the editor yet.
    expect(find.byType(RecipeEditorPage), findsNothing);
    final peek = find.byType(RecipePeek);
    expect(peek, findsOneWidget);
    expect(
      find.descendant(
        of: peek,
        matching: find.textContaining('FILM SIMULATION'),
      ),
      findsOneWidget,
    );

    // Tapping the row again folds it away.
    await tester.tap(find.text('Acros Street'));
    await tester.pumpAndSettle();
    expect(peek, findsNothing);

    await tester.tap(find.text('Acros Street'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: peek, matching: find.byTooltip('수정')));
    await tester.pumpAndSettle();

    expect(find.byType(RecipeEditorPage), findsOneWidget);
    await tester.tap(find.byTooltip('레시피 목록으로'));
    await tester.pumpAndSettle();
    expect(find.byType(RecipeEditorPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('넓은 화면에서 찾기를 바꿔도 편집 중인 레시피는 그대로다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));
    await startEditing(tester);
    final first = nameInEditor(tester);

    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.enterText(find.byType(TextField).first, 'acros');
    await tester.pumpAndSettle();

    expect(first, isNot('Acros Street'));
    expect(nameInEditor(tester), 'EDIT');
  });

  testWidgets('저장하지 않은 변경이 있으면 다른 레시피로 가기 전에 묻는다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));
    await startEditing(tester);
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.tap(find.text('ACROS'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Acros Street'));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 않은 변경을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('취소').last);
    await tester.pumpAndSettle();
    expect(nameInEditor(tester), 'EDIT');

    await tester.tap(find.text('Acros Street'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(shownName(tester), 'Acros Street', reason: '버리면 그 레시피를 본다');
    expect(find.byType(SettingsPlates), findsNothing);
  });

  testWidgets('편집 중 취소는 고친 것이 있으면 묻고, 버리면 보기로 돌아간다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));
    await startEditing(tester);
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('recipe-edit-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('저장하지 않은 변경을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPlates), findsNothing);
    expect(shownName(tester), 'Provia Day');
    expect(app.library.recipes.map((r) => r.name), isNot(contains('EDIT')));
  });

  testWidgets('넓은 화면에서 편집 중에 동기화로 버전이 붙어도 편집이 남는다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));
    await startEditing(tester);
    final id = app.library.recipes
        .firstWhere((r) => r.name == nameInEditor(tester))
        .id;
    await tester.enterText(find.byKey(const ValueKey('recipe-name')), 'EDIT');
    await tester.pump();

    await tester.runAsync(
      () => app.library.mergeRemoteVersions([
        RecipeVersion(
          recipeId: id,
          savedAt: DateTime.utc(2030),
          name: 'Synced',
          values: const {},
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(nameInEditor(tester), 'EDIT');
  });

  testWidgets('넓은 화면에서 고친 것이 없으면 동기화로 붙은 버전부터 다시 보인다', (tester) async {
    await seed(tester);
    await pump(tester, size: const Size(1280, 1000));
    await startEditing(tester);
    final id = app.library.recipes
        .firstWhere((r) => r.name == nameInEditor(tester))
        .id;

    await tester.runAsync(
      () => app.library.mergeRemoteVersions([
        RecipeVersion(
          recipeId: id,
          savedAt: DateTime.utc(2030),
          name: 'Synced',
          values: const {},
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('v2'), findsWidgets);
  });

  testWidgets('목록과 편집이 나란한 가장 좁은 폭에서 글자 2배여도 넘치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await seed(tester);
    await pump(tester, size: const Size(840, 1000));

    expect(find.byType(RecipeViewPane), findsOneWidget);
    expect(tester.takeException(), isNull);
    await startEditing(tester);
    expect(find.byType(SettingsPlates), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
