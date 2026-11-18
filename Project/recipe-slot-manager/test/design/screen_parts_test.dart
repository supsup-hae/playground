import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';

void main() {
  Future<void> pumpTile(WidgetTester tester, Size size, Widget tile) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: Center(child: tile)),
      ),
    );
  }

  testWidgets('뒤로 가기는 넓은 창에서 40, 휴대폰에서 44 네모이고 이름은 화면 읽기로만 준다', (tester) async {
    await pumpTile(
      tester,
      const Size(1280, 800),
      BackTile(label: '레시피 목록으로', onPressed: () {}),
    );
    expect(tester.getSize(find.byType(BackTile)), const Size(40, 40));
    expect(find.byTooltip('레시피 목록으로'), findsOneWidget);
    expect(find.text('레시피 목록으로'), findsNothing);

    await pumpTile(
      tester,
      const Size(360, 800),
      BackTile(label: '레시피 목록으로', onPressed: () {}),
    );
    expect(tester.getSize(find.byType(BackTile)), const Size(44, 44));
  });

  testWidgets('누르는 동안 화살표가 왼쪽으로 물러났다 떼면 돌아오고, 눌러진다', (tester) async {
    var backs = 0;
    await pumpTile(
      tester,
      const Size(1280, 800),
      BackTile(label: '뒤로', onPressed: () => backs++),
    );
    double arrowX() => tester.getCenter(find.byType(Icon)).dx;
    final rest = arrowX();

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(BackTile)),
    );
    await tester.pumpAndSettle();
    expect(arrowX(), lessThan(rest - 2));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(arrowX(), closeTo(rest, 0.5));
    expect(backs, 1);
  });

  testWidgets('누를 곳이 없으면 앞 화면으로 돌아간다', (tester) async {
    await pumpTile(
      tester,
      const Size(1280, 800),
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Center(child: BackTile())),
            ),
          ),
          child: const Text('열기'),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('이전 화면으로'));
    await tester.pumpAndSettle();
    expect(find.text('열기'), findsOneWidget);
  });
}
