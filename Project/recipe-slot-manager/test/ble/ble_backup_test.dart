import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/ble/ble_backup.dart';
import 'package:recipe_slot_manager/ble/file_transfer.dart';
import 'package:recipe_slot_manager/ble/fuji_gatt.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';

import 'fake_ble_link.dart';

void main() {
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('ble_backup_test');
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  BleBackupReader reader(FakeBleLink link, {CameraLog? log}) => BleBackupReader(
    link,
    directory: dir,
    log: log,
    clock: () => DateTime.utc(2026, 12, 14, 9, 30, 5),
    timings: const BleTimings.instant(),
  );

  Future<BleBackupError> failure(Future<Object?> run) async {
    try {
      await run;
    } on BleBackupError catch (e) {
      return e;
    }
    fail('no BleBackupError');
  }

  Map<String, Object?> cameras() =>
      jsonDecode(File(p.join(dir.path, 'ble-cameras.json')).readAsStringSync())
          as Map<String, Object?>;

  test('짝지은 카메라에서 설정 파일을 받아 풀어서 저장한다', () async {
    final link = FakeBleLink();
    final steps = <BleStep>[];

    final result = await reader(link)
        .read(onStep: (step, {received}) => steps.add(step));

    expect(p.basename(result.file.path), 'camera-X-T5-20261214-093005.dat');
    expect(result.file.readAsBytesSync(), settingsFile());
    expect(result.model, 'X-T5');
    expect(result.size, settingsFile().length);
    expect(result.wireSize, link.wire.length);
    expect(steps.first, BleStep.searching);
    expect(steps, containsAll([BleStep.registering, BleStep.receiving]));
    expect(steps, isNot(contains(BleStep.pairing)));
    // Status echoed with the XApp marker, then the client name.
    expect(link.writes[0].$1, FujiGatt.identification.name);
    expect(link.writes[0].$2, [0x07, 0x96, 0x00, 0x20]);
    expect(link.writes[1].$1, FujiGatt.clientName.name);
    expect(link.writes[1].$2, FujiGatt.clientNameValue());
    expect(cameras(), {
      'AA:BB': {'id': 0x20009607, 'tag': 'ABCDE'},
    });
    // Size and index before the download, then finish and success.
    final names = [for (final (name, _) in link.writes) name];
    expect(
      names.indexOf('Partial size'),
      lessThan(names.indexOf('File index')),
    );
    final results = [
      for (final (name, value) in link.writes)
        if (name == 'Transfer result') FileTransfer.u16(value),
    ];
    expect(results, [FileTransfer.resultFinish, FileTransfer.resultSuccess]);
    expect(link.subscribed, isNot(contains(FujiGatt.transactionState.name)));
    expect(link.subscribed, isNot(contains(FujiGatt.backupState.name)));
    expect(link.log.last, 'disconnect');
  });

  test('압축하지 않은 파일도 받는다', () async {
    final link = FakeBleLink(wire: settingsFile(model: 'X100VI'));

    final result = await reader(link).read();

    expect(result.model, 'X100VI');
    expect(result.file.readAsBytesSync(), settingsFile(model: 'X100VI'));
  });

  test('처음이면 페어링하고, 번호 확인 중 읽기 실패는 다시 읽는다', () async {
    final link = FakeBleLink(bonded: false, authFailures: 2);
    final steps = <BleStep>[];

    await reader(link).read(onStep: (step, {received}) => steps.add(step));

    expect(link.bonds, 1);
    expect(steps, contains(BleStep.pairing));
    expect(
      link.log.where((l) => l == 'read ${FujiGatt.identification.name}'),
      hasLength(3),
    );
  });

  test('페어링을 못 하면 notPaired', () async {
    final link = FakeBleLink(bonded: false, bondResult: false);

    expect((await failure(reader(link).read())).code, 'notPaired');
    expect(link.log.last, 'disconnect');
  });

  test('저장한 식별 번호가 있으면 그것을 쓴다', () async {
    final link = FakeBleLink();
    await reader(link).read();
    final again = FakeBleLink(status: Uint8List.fromList([1, 2, 3, 4]));
    await File(p.join(dir.path, 'camera-X-T5-20261214-093005.dat')).delete();

    await reader(again).read();

    expect(again.writes.first.$2, FileTransfer.le32(0x20009607));
  });

  test('저장한 식별 번호를 카메라가 거부하면 카메라 값으로 다시 연결한다', () async {
    await File(p.join(dir.path, 'ble-cameras.json')).writeAsString(
      jsonEncode({
        'AA:BB': {'id': 0x11111111, 'tag': 'ABCDE'},
      }),
    );
    final link = FakeBleLink(rejectIds: {0x11111111});

    await reader(link).read();

    expect(link.connects, 2);
    expect(cameras()['AA:BB'], {'id': 0x20009607, 'tag': 'ABCDE'});
  });

  test('카메라가 없으면 notFound, 예전 방식뿐이면 notSecure', () async {
    expect(
      (await failure(reader(FakeBleLink(adverts: [])).read())).code,
      'notFound',
    );
    final legacy = FakeBleLink(
      adverts: [FakeBleLink.camera(pairing: FujiPairing.legacy)],
    );
    expect((await failure(reader(legacy).read())).code, 'notSecure');
    expect(legacy.connects, 0);
  });

  test('짝지은 카메라를 먼저 고른다', () async {
    final link = FakeBleLink(
      adverts: [
        FakeBleLink.camera(address: 'NEW', bonded: false),
        FakeBleLink.camera(address: 'OLD'),
      ],
    );

    await reader(link).read();

    expect(cameras().keys, ['OLD']);
  });

  test('권한이 없으면 denied', () async {
    expect(
      (await failure(reader(FakeBleLink(access: false)).read())).code,
      'denied',
    );
  });

  test('파일 서비스가 없으면 protocol', () async {
    final link = FakeBleLink(services: [FujiGatt.connectedDevice]);

    expect((await failure(reader(link).read())).code, 'protocol');
    expect(link.log.last, 'disconnect');
  });

  test('바쁘다고 하면 취소하고 한 번 더 묻고, 그래도 바쁘면 busy', () async {
    final link = FakeBleLink(backupAnswers: [0, 0]);

    expect((await failure(reader(link).read())).code, 'busy');
    expect(link.writes.where((w) => w.$1 == 'Backup request'), hasLength(2));
    expect(
      [
        for (final (name, value) in link.writes)
          if (name == 'Transfer result') FileTransfer.u16(value),
      ],
      [FileTransfer.resultCancel, FileTransfer.resultCancel],
    );
    expect(link.subscribed, isNot(contains(FujiGatt.backupState.name)));
  });

  test('한 번 바쁘고 다음에 준비되면 받는다', () async {
    final link = FakeBleLink(backupAnswers: [0, FileTransfer.ready]);

    final result = await reader(link).read();

    expect(result.model, 'X-T5');
  });

  test('백업 요청에 답이 없으면 noAnswer', () async {
    final link = FakeBleLink(backupAnswers: [-1]);

    expect((await failure(reader(link).read())).code, 'noAnswer');
  });

  test('합계가 맞지 않으면 실패를 알리고 저장하지 않는다', () async {
    final link = FakeBleLink(sum: 0x1234);

    final error = await failure(reader(link).read());

    expect(error.code, 'protocol');
    expect(
      [
        for (final (name, value) in link.writes)
          if (name == 'Transfer result') FileTransfer.u16(value),
      ],
      [FileTransfer.resultFail],
    );
    expect(dir.listSync().where((f) => f.path.endsWith('.dat')), isEmpty);
  });

  test('설정 파일이 아니면 protocol', () async {
    final link = FakeBleLink(wire: Uint8List.fromList(List.filled(300, 1)));

    expect((await failure(reader(link).read())).code, 'protocol');
  });

  test('같은 이름의 백업이 있으면 덮어쓰지 않는다', () async {
    await reader(FakeBleLink()).read();
    final first = File(p.join(dir.path, 'camera-X-T5-20261214-093005.dat'));
    await first.writeAsBytes([9]);

    expect((await failure(reader(FakeBleLink()).read())).code, 'exists');
    expect(first.readAsBytesSync(), [9]);
  });

  test('찾은 카메라 이름을 알린다', () async {
    final names = <String>[];
    await reader(FakeBleLink()).read(onFound: names.add);
    expect(names, ['X-T5_1234']);
  });

  test('찾는 중에 그만두면 cancelled 로 끝나고 연결하지 않는다', () async {
    final link = _HeldScan();
    final r = reader(link);
    final run = failure(r.read());
    await Future<void>.delayed(Duration.zero);
    r.cancel();
    link.gate.complete();
    expect((await run).code, 'cancelled');
    expect(link.connects, 0);
  });

  test('받는 중에 그만두면 카메라에 실패를 알리고 cancelled', () async {
    final link = FakeBleLink();
    final r = reader(link);
    final error = await failure(
      r.read(
        onStep: (step, {received}) {
          if (step == BleStep.receiving) r.cancel();
        },
      ),
    );
    expect(error.code, 'cancelled');
    expect([
      for (final (name, value) in link.writes)
        if (name == 'Transfer result') FileTransfer.u16(value),
    ], contains(FileTransfer.resultFail));
    expect(
      dir.listSync().whereType<File>().where((f) => f.path.endsWith('.dat')),
      isEmpty,
    );
  });

  test('마지막으로 받은 백업 파일을 찾는다', () async {
    expect(await latestBleBackup(Directory(p.join(dir.path, 'none'))), isNull);
    File(p.join(dir.path, 'slots-X-T5.json')).writeAsStringSync('{}');
    final old = File(p.join(dir.path, 'camera-X-T5-20261201-000000.dat'))
      ..writeAsBytesSync([1]);
    old.setLastModifiedSync(DateTime(2026, 12, 1));
    final newer = File(p.join(dir.path, 'camera-X-T5-20261214-093005.dat'))
      ..writeAsBytesSync([1, 2]);
    newer.setLastModifiedSync(DateTime(2026, 12, 14));
    expect((await latestBleBackup(dir))?.path, newer.path);
  });
}

/// Scans until [gate] opens.
class _HeldScan extends FakeBleLink {
  final gate = Completer<void>();

  @override
  Future<List<FujiAdvert>> scan(Duration timeout) async {
    await gate.future;
    return super.scan(timeout);
  }
}
