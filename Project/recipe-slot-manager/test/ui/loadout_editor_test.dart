import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';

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

  Future<void> pump(WidgetTester tester, Loadout loadout, {Size? size}) =>
      app.pumpPage(
        tester,
        LoadoutEditorPage(library: app.library, loadout: loadout, isNew: false),
        size: size ?? TestApp.largeWindow,
      );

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
    await tester.tap(find.text('비움').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LoadoutEditorPage.slotKey(1)));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LoadoutEditorPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비움').last);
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

  testWidgets('삭제하면 세트가 목록에서 빠진다', (tester) async {
    final loadout = await prepare(tester);
    await pump(tester, loadout);

    await TestApp.tapAndWait(tester, find.byTooltip('삭제'));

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
}
