import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/ptp/ptp_string.dart';
import 'package:recipe_slot_manager/ptp/ptp_transport.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/put_in_slot.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() {
    app = TestApp();
    app.backups.directory.createSync(recursive: true);
  });

  tearDown(() => app.dispose());

  Future<void> pump(WidgetTester tester) => app.pumpPage(
    tester,
    Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => putInSlot(
            context,
            app.session,
            name: 'Night',
            values: const {'filmSimulation': 0x10, 'highlight': 1.5},
          ),
          child: const Text('넣기'),
        ),
      ),
    ),
  );

  testWidgets('연결하지 않았어도 연결해 슬롯을 고르게 하고, 백업을 남긴 뒤 그 슬롯에 쓴다', (tester) async {
    await pump(tester);

    await TestApp.tapAndWait(tester, find.text('넣기'));
    expect(find.textContaining('변경'), findsWidgets);
    await TestApp.tapAndWait(tester, find.byKey(putInSlotKey(3)));

    final slot = app.transport.slots[3]!;
    expect(slot[FujiProp.presetName], encodePtpString('Night'));
    final values = decodeSlot(SlotSnapshot(slot: 3, name: '', props: slot));
    expect(values['filmSimulation'], 0x10);
    expect(values['highlight'], 1.5);
    final backups = (await tester.runAsync(app.backups.list))!;
    expect(backups, hasLength(1));
    final backup = (await tester.runAsync(
      () => app.backups.load(backups.single),
    ))!;
    expect(backup.slots[2].name, 'Recipe 3', reason: '쓰기 전 값');
    expect(backup.slots[2].props[0xD19D], u16(3));
    expect(find.byType(SavePopup), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('카메라가 값을 거부하면 저장 팝업 대신 그 필드로 실패 팝업을 띄운다', (tester) async {
    app.transport.rejectSet[0xD19D] = 0x201D;
    await pump(tester);

    await TestApp.tapAndWait(tester, find.text('넣기'));
    await TestApp.tapAndWait(tester, find.byKey(putInSlotKey(3)));

    expect(find.text('저장 실패'), findsOneWidget);
    expect(find.text('일부 설정값을 저장하지 못했습니다: C3 하이라이트'), findsOneWidget);
  });

  testWidgets('다시 읽은 값이 쓴 값과 다르면 실패 팝업을 띄운다', (tester) async {
    await pump(tester);
    await TestApp.tapAndWait(tester, find.text('넣기'));
    app.transport.readbackOverride[0xD19D] = u16(99);

    await TestApp.tapAndWait(tester, find.byKey(putInSlotKey(3)));

    expect(find.text('저장 실패'), findsOneWidget);
    expect(find.text('일부 설정값을 저장하지 못했습니다: C3 하이라이트'), findsOneWidget);
  });

  testWidgets('카메라에서 읽지 못하면 슬롯을 묻지 않고 실패를 알린다', (tester) async {
    app.transport.failure = const PtpTransportException('없음');
    await pump(tester);

    await TestApp.tapAndWait(tester, find.text('넣기'));

    expect(find.byKey(putInSlotKey(1)), findsNothing);
    expect(find.text('카메라를 연결하지 못했습니다'), findsOneWidget);
  });
}
