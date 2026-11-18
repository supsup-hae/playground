import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';

void main() {
  Future<void> pump(WidgetTester tester, StateIcon icon) => tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(body: Center(child: icon)),
    ),
  );

  testWidgets('상태 아이콘은 이름을 화면 읽기·이름표로만 주고, 누르면 동작한다', (tester) async {
    var pressed = 0;
    await pump(
      tester,
      StateIcon(icon: AppIcons.plugs, label: '연결', onPressed: () => pressed++),
    );
    expect(find.byTooltip('연결'), findsOneWidget);
    expect(find.text('연결'), findsNothing);
    await tester.tap(find.byTooltip('연결'));
    expect(pressed, 1);
  });

  testWidgets('상태가 바뀌면 앞 아이콘이 사라지며 새 아이콘이 들어온다', (tester) async {
    await pump(tester, const StateIcon(icon: AppIcons.plugs, label: '연결'));
    await pump(
      tester,
      const StateIcon(icon: AppIcons.aperture, label: '연결 중', busy: true),
    );
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byIcon(AppIcons.plugs), findsOneWidget, reason: '나가는 중');
    expect(find.byIcon(AppIcons.aperture), findsOneWidget, reason: '들어오는 중');

    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(AppIcons.plugs), findsNothing);
  });

  final spinner = find.descendant(
    of: find.byType(StateIcon),
    matching: find.byType(RotationTransition),
  );

  testWidgets('일하는 동안은 아이콘이 돌고, 끝나면 멈춘다', (tester) async {
    double turns() => tester.widget<RotationTransition>(spinner).turns.value;
    await pump(
      tester,
      const StateIcon(
        icon: AppIcons.arrowsClockwise,
        label: '읽는 중',
        busy: true,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(turns(), greaterThan(0));

    await pump(
      tester,
      const StateIcon(icon: AppIcons.arrowsClockwise, label: '다시 읽기'),
    );
    expect(turns(), 0);
  });

  testWidgets('움직임 줄이기면 일하는 동안에도 돌지 않는다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: const Scaffold(
            body: StateIcon(
              icon: AppIcons.arrowsClockwise,
              label: '읽는 중',
              busy: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<RotationTransition>(spinner).turns.value, 0);
  });
}
