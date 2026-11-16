import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

void main() {
  Matrix4 transformOf(WidgetTester tester) => tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(MotionIcon),
          matching: find.byType(Transform),
        ),
      )
      .transform;

  testWidgets('버튼을 누르면 아이콘이 한 번 움직이고 제자리로 돌아온다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Center(
          child: IconButton(
            tooltip: '삭제',
            onPressed: () {},
            icon: const MotionIcon(AppIcons.trash),
          ),
        ),
      ),
    );
    expect(transformOf(tester), Matrix4.identity());

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(MotionIcon)),
    );
    // The button counts as pressed a moment after the finger lands.
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(AppMotion.press);
    expect(transformOf(tester), isNot(Matrix4.identity()), reason: '흔들리는 중');

    await gesture.up();
    await tester.pumpAndSettle();
    expect(transformOf(tester), Matrix4.identity());
  });

  testWidgets('active 가 켜질 때마다 움직인다 (탭을 고를 때)', (tester) async {
    Widget tab(bool selected) =>
        MaterialApp(home: MotionIcon(AppIcons.stack, active: selected));
    await tester.pumpWidget(tab(false));
    await tester.pumpWidget(tab(true));
    await tester.pump(AppMotion.press);
    expect(transformOf(tester), isNot(Matrix4.identity()));
    await tester.pumpAndSettle();
    expect(transformOf(tester), Matrix4.identity());
  });

  testWidgets('움직임 줄이기면 움직이지 않는다', (tester) async {
    Widget tab(bool selected) => MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MotionIcon(AppIcons.stack, active: selected),
      ),
    );
    await tester.pumpWidget(tab(false));
    await tester.pumpWidget(tab(true));
    await tester.pump(AppMotion.press);

    expect(transformOf(tester), Matrix4.identity());
  });

  test('아이콘마다 뜻에 맞는 움직임을 고른다', () {
    expect(MotionIcon.motionOf(AppIcons.arrowsClockwise), IconMotion.spin);
    expect(MotionIcon.motionOf(AppIcons.trash), IconMotion.wiggle);
    expect(MotionIcon.motionOf(AppIcons.plus), IconMotion.quarterTurn);
    expect(MotionIcon.motionOf(AppIcons.downloadSimple), IconMotion.drop);
    expect(MotionIcon.motionOf(AppIcons.camera), IconMotion.squeeze);
    expect(MotionIcon.motionOf(AppIcons.stack), IconMotion.hop);
  });
}
