import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_scale.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/ui/design_gallery_page.dart';

void main() {
  testWidgets('갤러리는 렌더 오류 없이 컴포넌트를 보이고 조작에 반응한다', (tester) async {
    tester.view
      ..physicalSize = const Size(1200, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: DesignGalleryPage()),
      ),
    );

    expect(find.byType(DialKnob), findsOneWidget);
    expect(find.byType(DialScale), findsNWidgets(2));
    expect(find.byType(SlotColumn), findsOneWidget);
    // 노브와 눈금이 같은 하이라이트 값을 나눠 보인다.
    expect(find.text('+1.5'), findsNWidgets(2));

    await tester.tap(find.text('Strong, Large'));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('지금 화면의 논리 크기와 배율을 보인다', (tester) async {
    tester.view
      ..physicalSize = const Size(1236, 2745)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(body: DesignGalleryPage()),
      ),
    );

    expect(find.text('화면 412 × 915 dp, 배율 3.0'), findsOneWidget);
  });
}
