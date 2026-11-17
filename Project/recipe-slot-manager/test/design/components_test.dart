import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/change_row.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/slot_badge.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

Widget _app(Widget child) => MaterialApp(
  theme: buildAppTheme(),
  home: Scaffold(body: child),
);

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final (hi, lo) = la > lb ? (la, lb) : (lb, la);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  test('글자색과 강조색은 바탕·면 대비 4.5:1 이상이다', () {
    for (final background in [
      AppColors.background,
      AppColors.surface,
      AppColors.surfaceRaised,
    ]) {
      for (final foreground in [
        AppColors.text,
        AppColors.textMuted,
        AppColors.textDim,
        AppColors.accent,
        AppColors.danger,
      ]) {
        expect(_contrast(foreground, background), greaterThanOrEqualTo(4.5));
      }
    }
  });

  test('작은 빨간 칩의 흰 글자와 실버 판 글자는 4.5:1 이상이다', () {
    expect(
      _contrast(const Color(0xFFFFFFFF), AppColors.chip),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrast(AppColors.plateText, AppColors.plate),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('강조색 채도는 80% 아래다 (무채색과 어울리도록)', () {
    expect(HSLColor.fromColor(AppColors.accent).saturation, lessThan(0.8));
  });

  test('경고색은 강조색과 밝기로도 구분된다 (흑백·색각 이상에서도)', () {
    expect(
      _contrast(AppColors.danger, AppColors.accent),
      greaterThanOrEqualTo(1.5),
    );
  });

  group('KnobSelector', () {
    late String? changed;

    Future<void> pump(WidgetTester tester) async {
      changed = null;
      await tester.pumpWidget(
        _app(
          KnobSelector<String>(
            label: '그레인',
            options: const [('off', '끔'), ('weak', '약'), ('strong', '강')],
            value: 'weak',
            onChanged: (v) => changed = v,
          ),
        ),
      );
    }

    testWidgets('선택지를 누르면 그 값을 알린다', (tester) async {
      await pump(tester);

      await tester.tap(find.text('강'));

      expect(changed, 'strong');
    });

    testWidgets('←→ 키로 옆 선택지로 옮긴다', (tester) async {
      await pump(tester);
      await tester.tap(find.text('약'));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(changed, 'strong');

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(changed, 'off');
    });

    testWidgets('고른 칸은 짙은 빨강 칩에 흰 글자로 보인다', (tester) async {
      await pump(tester);

      BoxDecoration? fillOf(String text) =>
          tester
                  .widget<AnimatedContainer>(
                    find
                        .ancestor(
                          of: find.text(text),
                          matching: find.byType(AnimatedContainer),
                        )
                        .first,
                  )
                  .decoration
              as BoxDecoration?;
      expect(fillOf('약')?.color, AppColors.chip);
      expect(
        DefaultTextStyle.of(tester.element(find.text('약'))).style.color,
        Colors.white,
      );
      expect(fillOf('강')?.color, isNot(AppColors.chip));
    });

    testWidgets('칸은 한 틀 안에 있고, 줄마다 틀 폭을 채운다', (tester) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: KnobSelector<String>(
                label: '그레인',
                showLabel: false,
                options: const [('off', '끔'), ('weak', '약'), ('strong', '강')],
                value: 'weak',
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('그레인'), findsNothing);
      final frame = tester.getRect(find.byKey(KnobSelector.frameKey));
      expect(frame.width, 300);
      final last = tester.getRect(
        find.ancestor(of: find.text('강'), matching: find.byType(InkWell)),
      );
      expect(frame.right - last.right, closeTo(3, 0.5), reason: '틀 선 1 + 안쪽 2');
    });

    testWidgets('fill 이 거짓이면 틀이 칸 폭만큼만 차지한다', (tester) async {
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 600,
              child: Wrap(
                children: [
                  KnobSelector<int>(
                    label: '보기',
                    showLabel: false,
                    fill: false,
                    options: const [(0, '목록'), (1, '지도')],
                    value: 0,
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(
        tester.getSize(find.byKey(KnobSelector.frameKey)).width,
        lessThan(300),
      );
    });

    testWidgets('세로 목록은 칸을 위에서 아래로 쌓고 ↑↓ 키로 옮긴다', (tester) async {
      String? picked;
      await tester.pumpWidget(
        _app(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 160,
              child: KnobSelector<String>(
                label: 'WB',
                axis: Axis.vertical,
                options: const [
                  ('a', 'Auto'),
                  ('d', 'Daylight'),
                  ('s', 'Shade'),
                ],
                value: 'd',
                onChanged: (v) => picked = v,
              ),
            ),
          ),
        ),
      );

      final tops = [
        for (final t in ['Auto', 'Daylight', 'Shade'])
          tester.getTopLeft(find.text(t)).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(
        tester.getTopLeft(find.text('Auto')).dx,
        tester.getTopLeft(find.text('Shade')).dx,
      );
      await tester.tap(find.text('Daylight'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      expect(picked, 's');
      picked = null;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      expect(picked, isNull, reason: '세로 목록은 ←→ 를 쓰지 않는다');
      expect(
        tester.getSemantics(find.byKey(KnobSelector.frameKey)).label,
        'WB',
      );
    });

    testWidgets('선택된 칸은 선택 상태로 읽힌다', (tester) async {
      await pump(tester);

      expect(
        tester.getSemantics(find.text('약')),
        isSemantics(isButton: true, isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('강')),
        isSemantics(isButton: true, isSelected: false),
      );
    });
  });

  group('ChangeRow', () {
    testWidgets('값이 바뀌면 이전 값과 이후 값을 함께 보이고 이후 값을 강조한다', (tester) async {
      await tester.pumpWidget(
        _app(const ChangeRow(label: '하이라이트', before: '-1', after: '+0.5')),
      );

      expect(find.text('-1'), findsOneWidget);
      final after = tester.widget<Text>(find.text('+0.5'));
      expect(after.style?.color, AppColors.plate);
    });

    testWidgets('값이 같으면 하나만 보이고 강조하지 않는다', (tester) async {
      await tester.pumpWidget(
        _app(const ChangeRow(label: '컬러', before: '+2', after: '+2')),
      );

      expect(find.text('+2'), findsOneWidget);
      final value = tester.widget<Text>(find.text('+2'));
      expect(value.style?.color, isNot(AppColors.accent));
    });

    testWidgets('넓은 폭에서는 값이 줄 오른쪽 끝에 붙는다', (tester) async {
      await tester.pumpWidget(
        _app(const ChangeRow(label: '하이라이트', before: '-1', after: '+0.5')),
      );

      final rowRight = tester.getTopRight(find.byType(ChangeRow)).dx;
      expect(tester.getTopRight(find.text('+0.5')).dx, closeTo(rowRight, 1));
    });

    testWidgets('좁은 폭에서 긴 값은 넘치지 않고 말줄임으로 줄인다', (tester) async {
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 240,
            child: ChangeRow(
              label: '필름 시뮬레이션',
              before: 'Classic Negative',
              after: 'Nostalgic Negative',
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('SlotBadge 는 C 번호를 보인다', (tester) async {
    await tester.pumpWidget(_app(const SlotBadge(slot: 3, active: true)));

    expect(find.text('C3'), findsOneWidget);
  });
}
