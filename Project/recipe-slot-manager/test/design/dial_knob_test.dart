import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_knob_painter.dart';

void main() {
  late List<double> changes;

  setUp(() => changes = []);

  /// 값은 부모가 들고 있다가 바뀐 값으로 다시 그린다. 노브 위아래로 스크롤할 공간을 둔다.
  Future<void> pumpKnob(
    WidgetTester tester, {
    double start = 0,
    double min = -5,
    double max = 5,
    double step = 1,
    double resetValue = 0,
  }) async {
    var value = start;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                const SizedBox(height: 300),
                Center(
                  child: DialKnob(
                    label: 'Clarity',
                    value: value,
                    min: min,
                    max: max,
                    step: step,
                    resetValue: resetValue,
                    onChanged: (v) => setState(() {
                      value = v;
                      changes.add(v);
                    }),
                  ),
                ),
                const SizedBox(height: 1200),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// 노브 판의 중심(화면 좌표).
  Offset center(WidgetTester tester) =>
      tester.getTopLeft(find.byKey(DialKnob.knobKey)) + DialKnobMetrics.center;

  testWidgets('이름은 대문자로, 값은 아래에 보인다', (tester) async {
    await pumpKnob(tester, start: -3);

    expect(find.text('CLARITY'), findsOneWidget);
    expect(find.text('−3'), findsOneWidget);
  });

  testWidgets('판을 시계 방향으로 90° 돌리면 작은 값(Clarity 는 30° 당 1)이 인덱스로 온다', (
    tester,
  ) async {
    await pumpKnob(tester);
    final c = center(tester);

    final gesture = await tester.startGesture(c + const Offset(0, -40));
    for (final deg in [15, 30, 45, 60, 75, 90]) {
      final a = deg * math.pi / 180;
      await gesture.moveTo(c + Offset(40 * math.sin(a), -40 * math.cos(a)));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(changes.last, -3);
  });

  testWidgets('스크롤 목록 안에서도 노브를 아래로 밀면 판이 돌고 목록은 스크롤되지 않는다', (tester) async {
    await pumpKnob(tester);
    final c = center(tester);
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));

    // 왼쪽 인덱스 근처에서 아래로 = 반시계 방향 → 큰 값이 인덱스로 온다.
    final gesture = await tester.startGesture(c + const Offset(-44, -20));
    for (var i = 1; i <= 8; i++) {
      await gesture.moveBy(const Offset(0, 6));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(changes.last, greaterThan(0));
    expect(scrollable.position.pixels, 0);
  });

  testWidgets('마우스 휠은 노브를 돌리고 목록을 스크롤하지 않는다', (tester) async {
    await pumpKnob(tester);
    final c = center(tester);
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));

    tester.binding.handlePointerEvent(
      PointerScrollEvent(position: c, scrollDelta: const Offset(0, 17)),
    );
    await tester.pumpAndSettle();

    expect(changes.last, 2, reason: '8 당 한 칸');
    expect(scrollable.position.pixels, 0);
  });

  testWidgets('방향 키로 한 칸씩, Home·End 로 끝 값', (tester) async {
    await pumpKnob(tester);
    await tester.tap(find.byKey(DialKnob.knobKey), warnIfMissed: false);
    await tester.pump();

    for (final key in [
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.end,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }

    expect(changes, [1, 2, 5]);
  });

  testWidgets('가운데 단추를 누르면 초기값으로 돌아간다', (tester) async {
    await pumpKnob(tester, start: 3, resetValue: 0);

    await tester.tap(find.byKey(DialKnob.resetKey));
    await tester.pumpAndSettle();

    expect(changes, [0]);
  });

  testWidgets('값을 누르면 직접 입력하고, 범위 밖이면 끝 값으로 맞춘다', (tester) async {
    await pumpKnob(tester, min: -2, max: 4, step: 0.5);

    await tester.tap(find.text('0'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '1.3');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.tap(find.text('+1.5'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '9');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(changes, [1.5, 4]);
  });

  testWidgets('화면 읽기 프로그램에는 값을 가진 슬라이더로 보이고, 올리기·내리기 동작이 있다', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpKnob(tester, start: 1);

    final node = tester.getSemantics(find.byKey(DialKnob.knobKey));
    expect(node.label, 'Clarity');
    expect(node.value, '+1');
    expect(node.increasedValue, '+2');
    expect(node.decreasedValue, '0');
    semantics.dispose();
  });
}
