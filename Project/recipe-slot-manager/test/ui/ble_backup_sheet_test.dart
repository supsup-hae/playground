import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ble/ble_backup.dart';
import 'package:recipe_slot_manager/ble/ble_link.dart';
import 'package:recipe_slot_manager/ble/fuji_gatt.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/ui/ble_backup_sheet.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

import '../ble/fake_ble_link.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ble_sheet_test');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  final cameraNames = <String?>[];

  Future<void> settle(WidgetTester tester) async {
    // File work runs outside the fake clock, short waits on it: take turns
    // until the read has ended.
    for (var i = 0; i < 50; i++) {
      // The buttons cross-fade: ended once [그만두기] has left.
      if (find.byKey(BleBackupSheet.closeKey).evaluate().isNotEmpty &&
          find.byKey(BleBackupSheet.cancelKey).evaluate().isEmpty) {
        break;
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
  }

  Future<BleBackupReader> open(
    WidgetTester tester,
    FakeBleLink link, {
    CameraLog? log,
    bool wait = true,
  }) async {
    final reader = BleBackupReader(
      link,
      directory: dir,
      log: log,
      clock: () => DateTime.utc(2026, 12, 14, 9, 30, 5),
      timings: const BleTimings.instant(),
    );
    final camera = ValueNotifier<String?>(null);
    cameraNames.clear();
    camera.addListener(() => cameraNames.add(camera.value));
    addTearDown(camera.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showBleBackupSheet(context, reader, camera: camera),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pump();
    if (wait) await settle(tester);
    return reader;
  }

  testWidgets('받으면 체크와 파일 이름·기종·크기를 보이고, 카메라 막대에 이름을 잠깐 알린다', (tester) async {
    await open(tester, FakeBleLink());

    expect(find.text('백업을 받았습니다'), findsOneWidget);
    expect(find.text('camera-X-T5-20261214-093005.dat'), findsOneWidget);
    expect(find.textContaining('X-T5 · '), findsWidgets);
    expect(find.text('X-T5 · 설정 백업'), findsOneWidget);
    expect(cameraNames, ['X-T5', null]);

    await tester.tap(find.byKey(BleBackupSheet.closeKey));
    await tester.pumpAndSettle();
    expect(find.byType(BleBackupSheet), findsNothing);
  });

  testWidgets('못 찾으면 그 줄에 까닭·도움말과 [다시 찾기], 다시 찾으면 받는다', (tester) async {
    final log = CameraLog();
    final link = FakeBleLink(adverts: []);
    await open(tester, link, log: log);

    expect(find.textContaining('카메라를 찾지 못했습니다'), findsOneWidget);
    expect(find.textContaining('카메라 블루투스를 켜고'), findsOneWidget);
    expect(find.text('다시 찾기'), findsOneWidget);
    expect(
      log.entries.map((e) => e.$2),
      contains(startsWith('블루투스 백업 실패 (notFound)')),
    );

    link.adverts.add(FakeBleLink.camera());
    await tester.tap(find.byKey(BleBackupSheet.fixKey));
    await tester.pump();
    await settle(tester);
    expect(find.text('백업을 받았습니다'), findsOneWidget);
  });

  testWidgets('바쁘면 [다시], 페어링한 적 있으면 페어링 줄은 넘어간 것으로 보인다', (tester) async {
    await open(tester, FakeBleLink(backupAnswers: [0, 0]));

    expect(find.textContaining('카메라가 바쁩니다'), findsOneWidget);
    expect(find.textContaining('USB 케이블을 빼고'), findsOneWidget);
    expect(find.text('다시'), findsOneWidget);
    expect(find.text('페어링됨'), findsOneWidget);
  });

  testWidgets('블루투스가 꺼져 있으면 [블루투스 켜기]가 켜기를 묻고 다시 한다', (tester) async {
    final link = FakeBleLink()
      ..scanError = const BleException('disabled', 'off');
    await open(tester, link);

    expect(find.text('휴대폰 블루투스가 꺼져 있습니다'), findsOneWidget);
    link.scanError = null;
    await tester.tap(find.text('블루투스 켜기'));
    await tester.pump();
    await settle(tester);
    expect(link.enableRequests, 1);
    expect(find.text('백업을 받았습니다'), findsOneWidget);
  });

  testWidgets('권한을 두 번 거절하면 [설정 열기]로 바뀐다', (tester) async {
    final link = FakeBleLink(access: false);
    await open(tester, link);

    expect(find.text('권한 허용'), findsOneWidget);
    await tester.tap(find.byKey(BleBackupSheet.fixKey));
    await tester.pump();
    await settle(tester);
    expect(find.text('설정 열기'), findsOneWidget);
    await tester.tap(find.byKey(BleBackupSheet.fixKey));
    await tester.pump();
    expect(link.settingsOpened, 1);
  });

  testWidgets('찾는 중 [그만두기]는 판을 닫고 읽기를 멈춘다', (tester) async {
    final log = CameraLog();
    await open(tester, _NoAnswerScan(), log: log, wait: false);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('카메라 찾기'), findsOneWidget);
    expect(find.text('처음 한 번만'), findsOneWidget);

    await tester.tap(find.byKey(BleBackupSheet.cancelKey));
    await tester.pumpAndSettle();
    expect(find.byType(BleBackupSheet), findsNothing);
    expect(log.entries.map((e) => e.$2), contains('블루투스: 그만둠'));
  });

  testWidgets('연결 안 됨 화면의 블루투스 카드는 넘겨받을 때만 보이고, 마지막 백업을 보인다', (tester) async {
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
    expect(find.text('블루투스로 백업 받기'), findsOneWidget);
    expect(find.text(WaitingSlots.bluetoothHint), findsOneWidget);
    await tester.tap(find.byKey(WaitingSlots.bluetoothKey));
    expect(tapped, 1);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WaitingSlots(
            onBluetooth: () {},
            bluetoothNote: '마지막 오늘 09:30 · 61.2 KB',
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('마지막 오늘 09:30 · 61.2 KB'), findsOneWidget);
  });

  test('광고 이름 끝의 번호는 떼고 기종만 남긴다', () {
    expect(BleBackupSheet.cameraName('X-T5_1234'), 'X-T5');
    expect(BleBackupSheet.cameraName('X-T5'), 'X-T5');
    expect(BleBackupSheet.cameraName('ABCDE'), 'ABCDE');
  });
}

/// A scan that never ends, until it is stopped.
class _NoAnswerScan extends FakeBleLink {
  @override
  Future<List<FujiAdvert>> scan(Duration timeout) =>
      Completer<List<FujiAdvert>>().future;
}
