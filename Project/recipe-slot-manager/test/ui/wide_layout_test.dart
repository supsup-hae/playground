import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:recipe_slot_manager/ui/value_groups.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

/// Wide-window arrangements (design/canvas/WideOptions.dc.html).
void main() {
  void window(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('1-B 넓은 창의 연결 안 됨은 카메라 화면과 같은 두 칸에 흐린 판을 둔다', (tester) async {
    window(tester, const Size(1440, 900));
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: WaitingSlots())),
    );
    await tester.pump();

    expect(find.byType(FramedSplit), findsOneWidget);
    for (var slot = 1; slot <= 7; slot++) {
      expect(find.text('C$slot'), findsOneWidget);
    }
    expect(find.text('TONE'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('FILM')).dx,
      greaterThan(tester.getTopLeft(find.text('C1')).dx + 200),
      reason: '판 윤곽은 오른쪽 칸에',
    );
  });

  testWidgets('2-B 넓으면 FILM 위, TONE 과 WHITE BALANCE 는 아래에 나란히', (tester) async {
    window(tester, const Size(1200, 900));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueGroups(values: {'highlight': 10, 'whiteBalance': 2}),
          ),
        ),
      ),
    );
    double top(String t) => tester.getTopLeft(find.text(t)).dy;
    double left(String t) => tester.getTopLeft(find.text(t)).dx;

    expect(top('FILM'), lessThan(top('TONE')));
    expect(top('TONE'), top('WHITE BALANCE'));
    expect(left('TONE'), lessThan(left('WHITE BALANCE')));
    // FILM's rows sit in two columns across the width.
    expect(left('FILM SIMULATION'), lessThan(left('COLOR CHROME EFFECT')));
  });

  for (final (width, beside) in [
    (1700.0, true),
    (1200.0, true),
    (1100.0, false),
  ]) {
    testWidgets('A2 창 폭 $width: 사진 판은 1200 이상에서 값 판 520 옆에', (tester) async {
      window(tester, Size(width, 900));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SlotSplit(
              slots: Text('슬롯'),
              detail: Text('값'),
              aside: Text('사진'),
            ),
          ),
        ),
      );
      final detail = tester.getTopLeft(find.text('값'));
      final aside = tester.getTopLeft(find.text('사진'));
      if (beside) {
        expect(aside.dx - detail.dx, SlotSplit.detailWidth + 1);
        expect(aside.dy, detail.dy);
      } else {
        expect(aside.dx, detail.dx);
        expect(aside.dy, greaterThan(detail.dy));
      }
    });
  }
}
