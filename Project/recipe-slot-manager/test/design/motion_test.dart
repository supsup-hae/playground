import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

void main() {
  double opacityOf(WidgetTester tester, String text) => tester
      .widget<FadeTransition>(
        // The nearest one; the route above fades too.
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  testWidgets('Reveal: 뒤 차례일수록 늦게 나타나고, 끝나면 모두 보인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(
          children: [
            Reveal(child: Text('a')),
            Reveal(index: 3, child: Text('b')),
          ],
        ),
      ),
    );
    await tester.pump(AppMotion.stagger * 2);

    expect(opacityOf(tester, 'a'), greaterThan(0));
    expect(opacityOf(tester, 'b'), 0, reason: '아직 차례가 아니다');

    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'a'), 1);
    expect(opacityOf(tester, 'b'), 1);
  });

  testWidgets('움직임 줄이기면 Reveal 은 바로 보인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Reveal(index: 5, child: Text('a')),
        ),
      ),
    );

    expect(opacityOf(tester, 'a'), 1);
  });

  testWidgets('PressScale: 누르는 동안 작아졌다 떼면 돌아오고, 안쪽 누르기는 그대로 닿는다', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PressScale(
            child: TextButton(onPressed: () => taps++, child: const Text('a')),
          ),
        ),
      ),
    );
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(scale(), AppMotion.pressScale);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(taps, 1);
  });
}
