import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    int? selected,
    ValueChanged<int>? onSelect,
  }) => tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SlotColumn(
          selected: selected,
          onSelect: onSelect,
          slots: [
            for (var i = 0; i < 7; i++)
              (filled: i < 5, child: Text('레시피 ${i + 1}')),
          ],
        ),
      ),
    ),
  );

  testWidgets('C1 부터 C7 까지 위에서 아래로 놓인다', (tester) async {
    await pump(tester);

    final c1 = tester.getTopLeft(find.text('C1')).dy;
    final c7 = tester.getTopLeft(find.text('C7')).dy;
    expect(c7, greaterThan(c1));
    expect(find.text('레시피 7'), findsOneWidget);
  });

  testWidgets('칸을 누르면 그 슬롯 번호(1부터)를 알린다', (tester) async {
    final picked = <int>[];
    await pump(tester, onSelect: picked.add);

    await tester.tap(find.text('C3'));

    expect(picked, [3]);
  });

  testWidgets('고른 슬롯만 빨간 점이 보이고, 바꾸면 새 칸에서 튀어나온다', (tester) async {
    await pump(tester, selected: 2);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AnimatedScale>(find.byKey(SlotColumn.dotKey(2))).scale,
      1,
    );
    expect(
      tester.widget<AnimatedScale>(find.byKey(SlotColumn.dotKey(4))).scale,
      0,
    );

    await pump(tester, selected: 4);
    await tester.pumpAndSettle();

    expect(
      tester.widget<AnimatedScale>(find.byKey(SlotColumn.dotKey(2))).scale,
      0,
    );
    expect(
      tester.widget<AnimatedScale>(find.byKey(SlotColumn.dotKey(4))).scale,
      1,
    );
  });

  testWidgets('글자 크기를 1.5배로 키워도 두 줄 칸이 넘치지 않고 칸 높이도 1.5배가 된다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: Scaffold(
              body: SlotColumn(
                slots: [
                  for (var i = 0; i < 7; i++)
                    (
                      filled: i < 5,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text('이름 ${i + 1}'), Text('필름 ${i + 1}')],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(InkWell).first).height, 52 * 1.5);
  });
}
