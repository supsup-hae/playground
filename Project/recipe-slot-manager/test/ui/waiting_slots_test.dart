import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

void main() {
  testWidgets('연결 대기 J1+J2: 카드가 하나씩 골라진 듯 떠오르며 C1→C7 을 돈다', (tester) async {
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
    double top(int slot) => tester.getTopLeft(find.text('C$slot')).dy;
    final rest = top(3);

    // In the middle of C3's turn: only C3 is picked, and it is lifted.
    await tester.pump(
      WaitingSlots.step * 2 + const Duration(milliseconds: 350),
    );
    expect(lit(), [false, false, true, false, false, false, false]);
    expect(top(3), lessThan(rest));

    // C4's turn: C3 has settled back.
    await tester.pump(WaitingSlots.step + const Duration(milliseconds: 50));
    expect(lit()[3], isTrue);
    expect(lit()[2], isFalse);
    expect(top(3), rest);
  });

  testWidgets('움직임 줄이기면 카드가 서 있다', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Scaffold(body: WaitingSlots()),
      ),
    );
    await tester.pump(WaitingSlots.step);
    for (var slot = 1; slot <= 7; slot++) {
      expect(
        tester.widget<Text>(find.text('C$slot')).style?.color,
        isNot(AppColors.accent),
      );
    }
  });
}
