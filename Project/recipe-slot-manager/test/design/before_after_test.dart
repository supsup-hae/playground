import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/before_after.dart';

void main() {
  testWidgets('Tab 으로 닿으면 테두리가 보이고, ←/→ 로 선이 움직인다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Center(
          child: SizedBox(
            width: 400,
            child: BeforeAfter(
              before: SizedBox(height: 200),
              after: SizedBox(height: 200),
            ),
          ),
        ),
      ),
    );
    double lineCenter() =>
        tester.getCenter(find.byKey(BeforeAfter.lineKey)).dx -
        tester.getTopLeft(find.byType(BeforeAfter)).dx;
    final ring = find.descendant(
      of: find.byType(BeforeAfter),
      matching: find.byWidgetPredicate(
        (w) =>
            w is DecoratedBox &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).border ==
                const Border.fromBorderSide(focusRing),
      ),
    );
    expect(ring, findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(ring, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(lineCenter(), closeTo(240, 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(lineCenter(), closeTo(160, 1));
  });
}
