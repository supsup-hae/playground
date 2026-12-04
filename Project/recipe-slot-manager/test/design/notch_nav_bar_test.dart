import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/notch_nav_bar.dart';

const _items = [
  NotchNavItem(icon: AppIcons.filmStrip, label: '레시피'),
  NotchNavItem(icon: AppIcons.stack, label: '세트'),
  NotchNavItem(icon: AppIcons.camera, label: '카메라', tooltip: '사용자 설정 C1–C7'),
  NotchNavItem(icon: AppIcons.images, label: '사진'),
];

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  int selected = 0,
  bool dock = false,
  ValueChanged<int>? onSelected,
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(
    left: padding.left,
    right: padding.right,
    bottom: padding.bottom,
  );
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      home: Scaffold(
        bottomNavigationBar: NotchNavBar(
          items: _items,
          selected: selected,
          dock: dock,
          onSelected: onSelected ?? (_) {},
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('칸마다 아이콘 아래 이름이 보이고, 누르면 그 번호를 알린다', (tester) async {
    int? picked;
    await _pump(
      tester,
      size: const Size(360, 800),
      onSelected: (i) => picked = i,
    );

    for (final item in _items) {
      final icon = tester.getCenter(find.byIcon(item.icon));
      final label = tester.getCenter(find.text(item.label));
      expect(
        label.dy,
        greaterThan(icon.dy),
        reason: '${item.label} 이름은 아이콘 아래',
      );
      expect(
        (label.dx - icon.dx).abs(),
        lessThan(1),
        reason: '${item.label} 가운데 맞춤',
      );
    }

    await tester.tap(find.text('사진'));
    expect(picked, 3);
  });

  testWidgets('고른 칸은 고른 상태로 읽히고, 보이는 이름과 전체 이름을 함께 읽는다', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, size: const Size(360, 800), selected: 2);

    expect(
      tester.getSemantics(find.byKey(NotchNavBar.cellKey(2))),
      matchesSemantics(
        label: '카메라 사용자 설정 C1–C7',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
        hasFocusAction: true,
        isFocusable: true,
      ),
    );
    handle.dispose();
  });

  testWidgets('360 폭에서 칸은 90px 이고 누르는 영역은 48px 이상이다', (tester) async {
    await _pump(tester, size: const Size(360, 800));

    final cell = tester.getSize(find.byKey(NotchNavBar.cellKey(0)));
    expect(cell.width, 90);
    expect(cell.height, greaterThanOrEqualTo(48));
  });

  testWidgets('넓은 창에서는 칸 묶음이 가운데 560px 독이다', (tester) async {
    await _pump(tester, size: const Size(1280, 800), dock: true);

    final first = tester.getRect(find.byKey(NotchNavBar.cellKey(0)));
    final last = tester.getRect(find.byKey(NotchNavBar.cellKey(3)));
    expect(last.right - first.left, 560);
    expect(first.left, (1280 - 560) / 2);
  });

  testWidgets('글자를 크게 키운 좁은 화면에서도 넘치지 않는다', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, size: const Size(360, 800));

    expect(tester.takeException(), isNull);
  });

  testWidgets('가로로 눕힌 휴대폰에서는 양옆 안전 영역 안쪽에 칸을 둔다', (tester) async {
    await _pump(
      tester,
      size: const Size(800, 360),
      padding: const EdgeInsets.only(left: 40, right: 24),
    );

    final first = tester.getRect(find.byKey(NotchNavBar.cellKey(0)));
    final last = tester.getRect(find.byKey(NotchNavBar.cellKey(3)));
    expect(first.left, greaterThanOrEqualTo(40));
    expect(last.right, lessThanOrEqualTo(800 - 24));
  });

  testWidgets('제스처 막대 자리까지 막대 홈이 이어진다', (tester) async {
    await _pump(
      tester,
      size: const Size(360, 800),
      padding: const EdgeInsets.only(bottom: 24),
    );

    final bar = tester.getRect(find.byType(NotchNavBar));
    expect(bar.bottom, 800);
    expect(bar.height, NotchNavBar.compactHeight + 24);
  });

  testWidgets('R2: 알림이 있는 칸은 아이콘에 점, 읽을 때 함께 말한다', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          bottomNavigationBar: NotchNavBar(
            items: const [
              NotchNavItem(icon: AppIcons.filmStrip, label: '레시피'),
              NotchNavItem(
                icon: AppIcons.images,
                label: '사진',
                notice: '다시 연결할 폴더 있음',
              ),
            ],
            selected: 0,
            onSelected: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(NotchNavBar.noticeKey), findsOneWidget);
    expect(find.bySemanticsLabel('사진, 다시 연결할 폴더 있음'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('A4: 고른 칸만 채운 아이콘을 쓴다', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var selected = 1;
    late StateSetter setState;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: StatefulBuilder(
          builder: (context, set) {
            setState = set;
            return Scaffold(
              bottomNavigationBar: NotchNavBar(
                items: const [
                  NotchNavItem(
                    icon: AppIcons.filmStrip,
                    selectedIcon: AppIcons.filmStripFill,
                    label: '레시피',
                  ),
                  NotchNavItem(
                    icon: AppIcons.stack,
                    selectedIcon: AppIcons.stackFill,
                    label: '세트',
                  ),
                ],
                selected: selected,
                onSelected: (_) {},
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(AppIcons.stackFill), findsOneWidget);
    expect(find.byIcon(AppIcons.stack), findsNothing);
    expect(find.byIcon(AppIcons.filmStrip), findsOneWidget);

    setState(() => selected = 0);
    await tester.pumpAndSettle();
    expect(find.byIcon(AppIcons.filmStripFill), findsOneWidget);
    expect(find.byIcon(AppIcons.stack), findsOneWidget);
  });
}
