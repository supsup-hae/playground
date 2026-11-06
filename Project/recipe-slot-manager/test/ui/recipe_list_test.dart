import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/recipe_list_page.dart';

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

  Future<void> pump(WidgetTester tester) async {
    await app.pumpPage(
      tester,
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

  testWidgets('레시피가 없으면 빈 C1–C7 홈과 "레시피 없음"', (tester) async {
    await pump(tester);

    expect(find.text('레시피 없음'), findsOneWidget);
    expect(find.byType(SlotDots), findsOneWidget);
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
}
