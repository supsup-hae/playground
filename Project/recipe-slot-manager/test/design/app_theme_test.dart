import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/notch_nav_bar.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(),
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  testWidgets('맥에서도 버튼 높이가 40 아래로 줄지 않는다', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    try {
      await _pump(
        tester,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(onPressed: () {}, child: const Text('기본')),
            OutlinedButton(onPressed: () {}, child: const Text('테두리')),
            TextButton(onPressed: () {}, child: const Text('글자')),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, AppControl.touchMin),
              ),
              onPressed: () {},
              child: const Text('높이 지정'),
            ),
          ],
        ),
      );
      for (final label in ['기본', '테두리', '글자']) {
        final button = find.ancestor(
          of: find.text(label),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        );
        expect(
          tester.getSize(button).height,
          AppControl.buttonHeight,
          reason: label,
        );
      }
      expect(
        tester
            .getSize(
              find.ancestor(
                of: find.text('높이 지정'),
                matching: find.byType(FilledButton),
              ),
            )
            .height,
        AppControl.touchMin,
      );
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  group('키보드 포커스 테두리', () {
    const ring = BorderSide(
      color: AppColors.focus,
      width: AppControl.focusWidth,
    );
    final ringBox = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).border ==
              const Border.fromBorderSide(ring),
    );

    testWidgets('버튼은 Tab 으로 닿으면 테두리가 보인다', (tester) async {
      await _pump(
        tester,
        FilledButton(onPressed: () {}, child: const Text('저장')),
      );
      OutlinedBorder shape() =>
          tester
                  .widget<Material>(
                    find.descendant(
                      of: find.byType(FilledButton),
                      matching: find.byType(Material),
                    ),
                  )
                  .shape!
              as OutlinedBorder;
      expect(shape().side, isNot(ring));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(shape().side, ring);
    });

    testWidgets('하단 탭 칸은 Tab 으로 닿으면 테두리가 보인다', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            bottomNavigationBar: NotchNavBar(
              items: const [
                NotchNavItem(icon: AppIcons.filmStrip, label: '레시피'),
                NotchNavItem(icon: AppIcons.stack, label: '세트'),
              ],
              selected: 0,
              onSelected: (_) {},
            ),
          ),
        ),
      );
      expect(ringBox, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(NotchNavBar.cellKey(0)),
          matching: ringBox,
        ),
        findsOneWidget,
      );
    });

    testWidgets('슬롯 줄은 Tab 으로 닿으면 테두리가 보인다', (tester) async {
      await _pump(
        tester,
        SizedBox(
          width: 300,
          child: SlotColumn(
            slots: [
              for (var i = 0; i < 2; i++) (filled: true, child: Text('R$i')),
            ],
            onSelect: (_) {},
          ),
        ),
      );
      expect(ringBox, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(ringBox, findsOneWidget);
    });
  });

  testWidgets('알림 막대는 어두운 면에 본문 글자, 대화상자는 저장 팝업과 같은 AppRadius.xl', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('알림')));
                showDialog<void>(
                  context: context,
                  builder: (_) => const AlertDialog(title: Text('묻기')),
                );
              },
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    final bar = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(bar.color, AppColors.surfaceRaised);
    expect(
      tester
          .widget<DefaultTextStyle>(
            find
                .ancestor(
                  of: find.text('알림'),
                  matching: find.byType(DefaultTextStyle),
                )
                .first,
          )
          .style
          .color,
      AppColors.text,
    );
    final dialog = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(Material),
          )
          .first,
    );
    final radius =
        ((dialog.shape! as RoundedRectangleBorder).borderRadius as BorderRadius)
            .topLeft
            .x;
    expect(radius, AppRadius.xl);
  });

  testWidgets('마우스를 올리면 단추가 1.15 배 밝아지고 회색 덮개는 없다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: Center(
            child: FilledButton(onPressed: () {}, child: const Text('저장')),
          ),
        ),
      ),
    );
    Color fill() => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(FilledButton),
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;
    expect(fill(), AppColors.plate);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.byType(FilledButton)));
    await tester.pumpAndSettle();
    expect(fill(), hoverBright(AppColors.plate));
    expect(hoverBright(AppColors.plate), isNot(AppColors.plate));
    final style = Theme.of(tester.element(find.byType(FilledButton)))
        .filledButtonTheme
        .style!;
    expect(
      style.overlayColor!.resolve({WidgetState.hovered}),
      Colors.transparent,
    );
  });
}
