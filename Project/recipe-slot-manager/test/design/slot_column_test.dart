import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    int? selected,
    ValueChanged<int>? onSelect,
    bool still = false,
    bool reveal = false,
  }) => tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: Scaffold(
          body: SlotColumn(
            selected: selected,
            onSelect: onSelect,
            reveal: reveal,
            slots: [
              for (var i = 0; i < 7; i++)
                (filled: i < 5, child: Text('레시피 ${i + 1}')),
            ],
          ),
        ),
      ),
    ),
  );

  testWidgets('움직임 줄이기면 고른 칸이 움직임 없이 바로 바뀐다', (tester) async {
    await pump(tester, selected: 2, still: true);
    await pump(tester, selected: 4, still: true);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(
      tester.widget<AnimatedScale>(find.byKey(SlotColumn.dotKey(4))).scale,
      1,
    );
  });

  testWidgets('읽은 슬롯 줄은 흐림에서 4px 떠오르는 물결로 들어온다', (tester) async {
    await pump(tester, reveal: true);

    final reveals = tester.widgetList<Reveal>(find.byType(Reveal));
    expect(reveals, hasLength(7));
    expect(reveals.every((r) => r.blur), isTrue);
    await tester.pumpAndSettle();
  });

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

  testWidgets('Android 14 비선형 1.5배(큰 글자는 덜 키움)에서도 세트 카드 두 줄 칸이 넘치지 않는다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const _Android14Scale150()),
            child: Scaffold(
              body: SlotColumn(
                slots: [
                  for (var i = 0; i < 7; i++)
                    (
                      filled: true,
                      // 세트 카드 칸과 같은 두 줄: 이름(14, 굵게)과 필름(12).
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '레시피 ${i + 1}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Text(
                            'Classic Neg.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ],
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
    // 52 를 그대로 배율에 넣으면 52 에 머문다. 14 가 22 로 커지는 비율만큼 키운다.
    expect(
      tester.getSize(find.byType(InkWell).first).height,
      closeTo(52 * 22 / 14, 0.01),
    );
  });
}

/// Android 14 `FontScaleConverterFactory` 의 1.5배 표를 흉내 낸 비선형 배율.
/// 12→18, 14→22, 30 이상은 그대로(사이는 직선 보간).
class _Android14Scale150 extends TextScaler {
  const _Android14Scale150();

  static const _from = [0.0, 8.0, 10.0, 12.0, 14.0, 18.0, 20.0, 24.0, 30.0];
  static const _to = [0.0, 12.0, 15.0, 18.0, 22.0, 24.0, 26.0, 28.0, 30.0];

  @override
  double scale(double fontSize) {
    if (fontSize >= _from.last) return fontSize;
    for (var i = 1; i < _from.length; i++) {
      if (fontSize <= _from[i]) {
        final t = (fontSize - _from[i - 1]) / (_from[i] - _from[i - 1]);
        return _to[i - 1] + (_to[i] - _to[i - 1]) * t;
      }
    }
    return fontSize;
  }

  @override
  double get textScaleFactor => 1.5;
}
