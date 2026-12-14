import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ble/ble_backup.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/ui/ble_backup_dialog.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

import '../ble/fake_ble_link.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ble_dialog_test');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  Future<void> open(
    WidgetTester tester,
    FakeBleLink link,
    CameraLog log,
  ) async {
    final reader = BleBackupReader(
      link,
      directory: dir,
      log: log,
      clock: () => DateTime.utc(2026, 12, 14, 9, 30, 5),
      timings: const BleTimings.instant(),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBleBackupDialog(context, reader),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    // Builds the dialog, which starts reading.
    await tester.pump();
    // File work runs outside the fake clock, short waits on it: take
    // turns until the dialog has ended.
    for (var i = 0; i < 50; i++) {
      if (find.byKey(BleBackupDialog.closeKey).evaluate().isNotEmpty) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('받으면 파일 이름과 기종·크기를 보이고 닫기가 생긴다', (tester) async {
    final log = CameraLog();
    await open(tester, FakeBleLink(), log);

    expect(
      find.textContaining('camera-X-T5-20261214-093005.dat'),
      findsOneWidget,
    );
    expect(find.textContaining('X-T5 · '), findsOneWidget);

    await tester.tap(find.byKey(BleBackupDialog.closeKey));
    await tester.pumpAndSettle();
    expect(find.byType(BleBackupDialog), findsNothing);
  });

  testWidgets('못 받으면 까닭을 보이고 기록에 남긴다', (tester) async {
    final log = CameraLog();
    await open(tester, FakeBleLink(adverts: []), log);

    expect(find.textContaining('카메라를 찾지 못했습니다'), findsOneWidget);
    expect(find.byKey(BleBackupDialog.closeKey), findsOneWidget);
    expect(
      log.entries.map((e) => e.$2),
      contains(startsWith('블루투스 백업 실패 (notFound)')),
    );
  });

  testWidgets('연결 안 됨 화면의 블루투스 단추는 넘겨받을 때만 보인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: WaitingSlots())),
    );
    expect(find.byKey(WaitingSlots.bluetoothKey), findsNothing);

    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: WaitingSlots(onBluetooth: () => tapped++)),
      ),
    );
    await tester.tap(find.byKey(WaitingSlots.bluetoothKey));
    expect(tapped, 1);
  });
}
