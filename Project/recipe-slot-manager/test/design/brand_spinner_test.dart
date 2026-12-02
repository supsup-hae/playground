import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';

void main() {
  BrandMarkPainter painter(WidgetTester tester) =>
      tester
              .widget<CustomPaint>(
                find.descendant(
                  of: find.byType(BrandSpinner),
                  matching: find.byType(CustomPaint),
                ),
              )
              .painter!
          as BrandMarkPainter;

  testWidgets('작업 중 표시는 돌지 않고 빨간 점만 커졌다 돌아온다', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(child: BrandSpinner(size: 28)),
      ),
    );
    expect(
      find.descendant(
        of: find.byType(BrandSpinner),
        matching: find.byType(RotationTransition),
      ),
      findsNothing,
    );
    expect(painter(tester).dots!.first.scale, 1);
    // The board's breath: biggest and dimmest at 45% of 1.6s.
    await tester.pump(const Duration(milliseconds: 720));
    final peak = painter(tester).dots!.first;
    expect(peak.scale, closeTo(1.35, 0.001));
    expect(peak.color.a, closeTo(0.8, 0.01));
    await tester.pump(const Duration(milliseconds: 860));
    expect(painter(tester).dots!.first.scale, closeTo(1, 0.01));
  });

  testWidgets('움직임 줄이기면 점이 멈춰 있다', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: BrandSpinner(size: 28)),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(painter(tester).dots!.first.scale, 1);
  });
}
