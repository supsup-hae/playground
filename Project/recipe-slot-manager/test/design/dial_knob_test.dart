import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_knob_painter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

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

  /// 판 둘레의 원형 포커스 링(판 색 테두리).
  Finder focusRing() => find.byWidgetPredicate((w) {
    if (w is! DecoratedBox) return false;
    final d = w.decoration;
    return d is BoxDecoration &&
        d.shape == BoxShape.circle &&
        d.border is Border &&
        (d.border as Border).top.color == AppColors.plate;
  });

  /// 노브의 키보드 포커스 노드(노브 안에서 가장 먼저 있는 Focus).
  FocusNode knobFocus(WidgetTester tester) => tester
      .widget<Focus>(
        find
            .descendant(
              of: find.byKey(DialKnob.knobKey),
              matching: find.byType(Focus),
            )
            .first,
      )
      .focusNode!;

  testWidgets('이름은 대문자로, 값은 아래에 보인다', (tester) async {
    await pumpKnob(tester, start: -3);

    expect(find.text('CLARITY'), findsOneWidget);
    expect(find.text('−3'), findsOneWidget);
  });

  /// Slides a finger from [from] to [to] (relative to the disc centre) in
  /// 8 px moves.
  Future<void> slide(WidgetTester tester, Offset from, Offset to) async {
    final c = center(tester);
    final gesture = await tester.startGesture(c + from);
    final moves = ((to - from).distance / 8).ceil();
    for (var i = 0; i < moves; i++) {
      await gesture.moveBy((to - from) / moves.toDouble());
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }

  testWidgets('판을 잡고 돌린다: 왼쪽을 내리면 값이 내리고 오른쪽을 내리면 오른다', (tester) async {
    await pumpKnob(tester);
    await slide(tester, const Offset(-40, -36), const Offset(-40, 36));
    expect(changes, [-1], reason: '왼쪽을 내리면 판이 반시계로 돈다');

    changes.clear();
    await slide(tester, const Offset(40, -36), const Offset(40, 36));
    expect(changes, [0], reason: '오른쪽을 내리면 판이 시계로 돈다');
  });

  testWidgets('위쪽을 오른쪽으로 밀면 오르고 아래쪽을 오른쪽으로 밀면 내린다', (tester) async {
    await pumpKnob(tester);
    await slide(tester, const Offset(-36, -40), const Offset(36, -40));
    expect(changes, [1]);

    changes.clear();
    await slide(tester, const Offset(-36, 40), const Offset(36, 40));
    expect(changes, [0]);
  });

  testWidgets('손가락은 판보다 1.5배 돌아야 한 칸 간다(덜 민감하게)', (tester) async {
    await pumpKnob(tester);
    // About 41° round the centre: more than one disc step (30°) but less
    // than 1.5 of it.
    await slide(tester, const Offset(-40, -15), const Offset(-40, 15));
    expect(changes, isEmpty);
  });

  testWidgets('가운데 단추 위를 지나가도 값이 튀지 않는다', (tester) async {
    await pumpKnob(tester);
    await slide(tester, const Offset(0, -48), const Offset(0, 48));
    expect(changes, isEmpty);
  });

  testWidgets('스크롤 목록 안에서도 노브를 아래로 밀면 값이 내리고 목록은 스크롤되지 않는다', (tester) async {
    await pumpKnob(tester);
    final c = center(tester);
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));

    final gesture = await tester.startGesture(c + const Offset(-44, -20));
    for (var i = 1; i <= 8; i++) {
      await gesture.moveBy(const Offset(0, 6));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(changes.last, lessThan(0));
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

  testWidgets('가운데 단추는 Tab 으로 닿고 Enter 로 초기값으로 돌아간다', (tester) async {
    await pumpKnob(tester, start: 3, resetValue: 0);

    // The knob first, then its reset button.
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(
      FocusManager.instance.primaryFocus?.rect,
      tester.getRect(find.byKey(DialKnob.resetKey)),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();

    expect(changes, [0]);
  });

  testWidgets('휴대폰에서 가운데 단추의 누르는 영역은 44 이상이다', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpKnob(tester);

    expect(
      tester.getSize(find.byKey(DialKnob.resetKey)).shortestSide,
      greaterThanOrEqualTo(AppControl.touchMin),
    );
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

  testWidgets('직접 입력 중 휠로 바꾼 값은 바깥을 눌러 끝내도 옛 글자로 되돌아가지 않는다', (tester) async {
    await pumpKnob(tester);
    await tester.tap(find.text('0'));
    await tester.pump();

    // 글자는 고치지 않고 노브 위에서 휠을 두 칸 굴린다(8 픽셀마다 한 칸).
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: center(tester),
        scrollDelta: const Offset(0, 16),
      ),
    );
    await tester.pumpAndSettle();
    expect(changes, [2]);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(changes, [2]);
    expect(find.text('+2'), findsOneWidget);
  });

  testWidgets('직접 입력에 NaN 을 넣고 제출하면 값이 바뀌지 않는다', (tester) async {
    await pumpKnob(tester, start: 1);
    await tester.tap(find.text('+1'));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'NaN');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(changes, isEmpty);
    expect(find.text('+1'), findsOneWidget);
  });

  testWidgets('끝 값을 넘겨 돌렸다가 되돌리면 멈춤 없이 바로 끝 값에서 벗어난다', (tester) async {
    await pumpKnob(tester, start: -5);
    // Turns about 84° on past -5, then back the same way.
    final c = center(tester);
    final gesture = await tester.startGesture(c + const Offset(-40, -36));
    for (var i = 0; i < 9; i++) {
      await gesture.moveBy(const Offset(0, 8));
      await tester.pump();
    }
    expect(changes, isEmpty);
    for (var i = 0; i < 9; i++) {
      await gesture.moveBy(const Offset(0, -8));
      await tester.pump();
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(changes, isNotEmpty);
    expect(changes.first, -4);
  });

  testWidgets('Tab 으로 키보드 포커스가 오면 판 둘레에 포커스 링이 보인다', (tester) async {
    await pumpKnob(tester);
    expect(focusRing(), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    expect(knobFocus(tester).hasFocus, isTrue);
    expect(focusRing(), findsOneWidget);
  });

  testWidgets('터치로 눌러 포커스가 와도 포커스 링은 보이지 않는다', (tester) async {
    await pumpKnob(tester);

    await tester.tapAt(center(tester) + const Offset(0, -40));
    await tester.pumpAndSettle();

    expect(knobFocus(tester).hasFocus, isTrue);
    expect(focusRing(), findsNothing);
  });
}
