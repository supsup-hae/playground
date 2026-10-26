import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';

void main() {
  test('32px 이하는 점 하나짜리 작은 판, 그보다 크면 점 7개 큰 판', () {
    expect(BrandMarkPlate.forSize(16), BrandMarkPlate.small);
    expect(BrandMarkPlate.forSize(32), BrandMarkPlate.small);
    expect(BrandMarkPlate.forSize(33), BrandMarkPlate.full);
    expect(BrandMarkPlate.full.dots, hasLength(7));
    expect(BrandMarkPlate.small.dots, hasLength(1));
  });

  testWidgets('마크는 앱 이름을 읽어 주는 그림이다', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: BrandMark(size: 40))),
    );

    expect(find.bySemanticsLabel('Recipe Slot Manager'), findsOneWidget);
    expect(tester.getSize(find.byType(BrandMark)), const Size(40, 40));
    semantics.dispose();
  });
}
