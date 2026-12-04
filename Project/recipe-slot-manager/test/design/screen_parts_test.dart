import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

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

  testWidgets('본문은 1920 까지만 넓어지고 넘으면 가운데, 안쪽 MediaQuery 폭도 1920', (
    tester,
  ) async {
    double? seen;
    final body = MaxBodyWidth(
      child: Builder(
        builder: (context) {
          seen = MediaQuery.sizeOf(context).width;
          return const SizedBox.expand(key: Key('body'));
        },
      ),
    );
    tester.view.physicalSize = const Size(2560, 1440);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: body));
    final rect = tester.getRect(find.byKey(const Key('body')));
    expect(rect.width, 1920);
    expect(rect.left, 320);
    expect(seen, 1920);

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: body));
    expect(tester.getRect(find.byKey(const Key('body'))).width, 1440);
    expect(seen, 1440);
  });

  testWidgets('창이 1920 을 넘나들어도 본문 상태가 남는다', (tester) async {
    tester.view.physicalSize = const Size(2560, 1440);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const MaxBodyWidth(child: Scaffold(body: TextField())),
      ),
    );
    await tester.enterText(find.byType(TextField), '고치던 값');

    for (final size in [const Size(1440, 900), const Size(2560, 1440)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(find.text('고치던 값'), findsOneWidget, reason: '$size');
    }
  });

  testWidgets('단추는 넓은 창에서 40, 휴대폰에서 44', (tester) async {
    Future<double> height(Size size) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          builder: appThemeBuilder,
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton(onPressed: () {}, child: const Text('주')),
                  OutlinedButton(onPressed: () {}, child: const Text('보조')),
                  TextButton(onPressed: () {}, child: const Text('글자')),
                ],
              ),
            ),
          ),
        ),
      );
      final heights = {
        for (final type in [FilledButton, OutlinedButton, TextButton])
          // The drawn button, not the tap target padding around it.
          tester
              .getSize(
                find
                    .descendant(
                      of: find.byType(type),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .height,
      };
      expect(heights, hasLength(1));
      return heights.single;
    }

    addTearDown(tester.view.reset);
    expect(await height(const Size(1280, 800)), 40);
    expect(await height(const Size(400, 800)), 44);
  });

  testWidgets('ActionRow: 단추는 오른쪽 끝에 [보조][주], 위험한 것은 왼쪽 끝', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: ActionRow(
              danger: TextButton(onPressed: () {}, child: const Text('삭제')),
              children: [
                OutlinedButton(onPressed: () {}, child: const Text('닫기')),
                FilledButton(onPressed: () {}, child: const Text('저장')),
              ],
            ),
          ),
        ),
      ),
    );
    final danger = tester.getRect(find.widgetWithText(TextButton, '삭제'));
    final close = tester.getRect(find.widgetWithText(OutlinedButton, '닫기'));
    final save = tester.getRect(find.widgetWithText(FilledButton, '저장'));
    expect(danger.left, 0);
    expect(save.right, 400);
    expect(close.right, lessThan(save.left));
    expect(save.left - close.right, AppSpacing.sm);
  });

  testWidgets('ErrorLine: 경고 아이콘, 한 줄, 다시 하기를 누르면 부른다', (tester) async {
    var tries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ErrorLine('드라이브를 읽지 못했습니다', onRetry: () => tries++),
          ),
        ),
      ),
    );
    expect(find.text('드라이브를 읽지 못했습니다'), findsOneWidget);
    await tester.tap(find.text('다시 하기'));
    expect(tries, 1);
  });

  testWidgets('ScreenHeader: titleWidget 이 있으면 글자 대신 그것을 그린다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ScreenHeader('a.jpg', titleWidget: Text('그림 제목'))),
      ),
    );
    expect(find.text('그림 제목'), findsOneWidget);
    expect(find.text('a.jpg'), findsNothing);
  });
}
