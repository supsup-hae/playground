import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';

void main() {
  Future<void> pump(WidgetTester tester, Size size, Widget button) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(body: Center(child: button)),
      ),
    );
  }

  Size sizeOf(WidgetTester tester) => tester.getSize(find.byType(IconButton));

  testWidgets('아이콘 단추는 넓은 창에서 40, 휴대폰에서 44 이고 이름은 이름표로만 준다', (tester) async {
    var pressed = 0;
    final button = AppIconButton(
      label: '새 레시피',
      onPressed: () => pressed++,
      icon: const Icon(AppIcons.plus),
    );
    await pump(tester, const Size(1280, 800), button);
    expect(sizeOf(tester), const Size(40, 40));
    expect(find.byTooltip('새 레시피'), findsOneWidget);
    expect(find.text('새 레시피'), findsNothing);
    await tester.tap(find.byType(IconButton));
    expect(pressed, 1);

    await pump(tester, const Size(360, 800), button);
    expect(sizeOf(tester), const Size(44, 44));
  });

  testWidgets('수가 있으면 배지로 보이고, 0 이면 숨긴다', (tester) async {
    await pump(
      tester,
      const Size(1280, 800),
      const AppIconButton(
        label: '사진 폴더 2곳',
        count: 2,
        icon: Icon(AppIcons.folderSimple),
      ),
    );
    expect(find.text('2'), findsOneWidget);

    await pump(
      tester,
      const Size(1280, 800),
      const AppIconButton(
        label: '사진 폴더 0곳',
        count: 0,
        icon: Icon(AppIcons.folderSimple),
      ),
    );
    expect(find.byType(Badge), findsNothing);
  });

  testWidgets('테 있는 모양은 테를, 사진 위 모양은 둥근 바탕을 쓴다', (tester) async {
    ButtonStyle? styleOf(WidgetTester tester) =>
        tester.widget<IconButton>(find.byType(IconButton)).style;

    await pump(
      tester,
      const Size(1280, 800),
      AppIconButton(
        look: IconButtonLook.outline,
        label: '새 세트',
        onPressed: () {},
        icon: const Icon(AppIcons.plus),
      ),
    );
    expect(styleOf(tester)!.side!.resolve({}), isNotNull);

    await pump(
      tester,
      const Size(1280, 800),
      AppIconButton(
        look: IconButtonLook.photo,
        label: '다음 사진',
        onPressed: () {},
        icon: const Icon(AppIcons.caretRight),
      ),
    );
    expect(styleOf(tester)!.shape!.resolve({}), isA<CircleBorder>());
    expect(styleOf(tester)!.backgroundColor!.resolve({}), isNotNull);
  });

  testWidgets('색을 주면 꺼져 있어도 그 색을 지킨다(상태 아이콘)', (tester) async {
    const red = Color(0xFFE85A47);
    await pump(
      tester,
      const Size(1280, 800),
      const AppIconButton(
        label: '연결 중',
        color: red,
        icon: Icon(AppIcons.aperture),
      ),
    );
    final style = tester.widget<IconButton>(find.byType(IconButton)).style!;
    expect(style.foregroundColor!.resolve({WidgetState.disabled}), red);
  });
}
