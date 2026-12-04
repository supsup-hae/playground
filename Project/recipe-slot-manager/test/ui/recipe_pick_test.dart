import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/recipe_pick.dart';

void main() {
  Recipe recipe(String id, String name) => Recipe(
    id: id,
    name: name,
    values: const {},
    updatedAt: DateTime.utc(2026),
  );
  final recipes = [recipe('a', 'Night'), recipe('b', 'Day')];

  Future<List<Recipe?>> pump(
    WidgetTester tester, {
    String name = 'Night',
    bool allowEmpty = false,
    bool pending = false,
  }) async {
    final picked = <Recipe?>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: RecipePick(
              name: name,
              film: '',
              recipes: recipes,
              currentId: name == 'Night' ? 'a' : null,
              allowEmpty: allowEmpty,
              pending: pending,
              usedIn: (r) => r.id == 'b' ? 'C4' : '',
              onPicked: picked.add,
            ),
          ),
        ),
      ),
    );
    return picked;
  }

  testWidgets('44 높이이고, 메뉴에서 고른 레시피를 넘긴다', (tester) async {
    final picked = await pump(tester);
    expect(tester.getSize(find.byType(RecipePick)).height, RecipePick.height);

    await tester.tap(find.byType(RecipePick));
    await tester.pumpAndSettle();
    expect(find.text('C4'), findsOneWidget, reason: 'Day 는 C4 에 있다');
    expect(find.text('비워 둠'), findsNothing);
    await tester.tap(find.text('Day').last);
    await tester.pumpAndSettle();
    expect(picked.single?.id, 'b');
  });

  testWidgets('세트에서는 비워 둠을 고를 수 있고, 빈 칸은 비워 둠을 보인다', (tester) async {
    final picked = await pump(tester, name: '', allowEmpty: true);
    expect(find.text('비워 둠'), findsOneWidget);

    await tester.tap(find.byType(RecipePick));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비워 둠').last);
    await tester.pumpAndSettle();
    expect(picked, [null]);
  });

  testWidgets('저장 전이면 왼쪽에 빨간 막대가 있다', (tester) async {
    await pump(tester);
    expect(find.byKey(RecipePick.pendingKey), findsNothing);
    await pump(tester, pending: true);
    await tester.pumpAndSettle();
    final bar = tester.getSize(find.byKey(RecipePick.pendingKey));
    expect(bar.width, 3);
  });
}
