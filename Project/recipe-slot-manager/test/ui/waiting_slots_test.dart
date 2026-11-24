import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

void main() {
  testWidgets('연결 대기: 모두 꺼진 뒤 C1부터 C7까지 차례로 켜져 남는다', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: WaitingSlots())),
    );
    List<bool> lit() => [
      for (var slot = 1; slot <= 7; slot++)
        tester.widget<Text>(find.text('C$slot')).style?.color ==
            AppColors.accent,
    ];

    await tester.pump(WaitingSlots.step ~/ 2);
    expect(lit(), List.filled(7, false));

    await tester.pump(WaitingSlots.step * 3);
    expect(lit(), [true, true, true, false, false, false, false]);

    await tester.pump(WaitingSlots.step * 4);
    expect(lit(), List.filled(7, true));
  });
}
