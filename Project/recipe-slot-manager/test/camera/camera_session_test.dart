import 'dart:async';

import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/fuji_camera.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/ptp/ptp_string.dart';
import 'package:recipe_slot_manager/ptp/ptp_transport.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;

  setUp(() => app = TestApp());
  tearDown(() => app.dispose());

  test('카메라가 빠졌다는 알림을 받으면 연결 안 됨으로 돌아가 다시 연결할 수 있다', () async {
    await app.session.connect();
    expect(app.session.connected, isTrue);

    app.session.markDisconnected();

    expect(app.session.connected, isFalse);
    expect(app.session.model, isNull);
    expect(app.session.log.entries.last.$2, '카메라 연결 끊김');

    await app.session.connect();
    expect(app.session.connected, isTrue);
  });

  test('카메라를 꽂으면 잠깐 기다려 연결하고, 실패하면 화면에 띄우지 않고 한 번 더 시도한다', () async {
    app.transport.connectFailures.add(
      const PtpTransportException('카메라가 응답을 거부했습니다'),
    );
    final shown = <String?>[];
    app.session.addListener(() => shown.add(app.session.connectFailure));

    await Future.wait([
      app.session.connectAfterAttach(
        settle: Duration.zero,
        retryAfter: Duration.zero,
      ),
      // A second report while the first is under way starts nothing.
      app.session.connectAfterAttach(settle: Duration.zero),
    ]);

    expect(app.session.connected, isTrue);
    expect(shown.whereType<String>(), isEmpty, reason: '다시 시도할 실패는 띄우지 않음');
    final lines = app.session.log.entries.map((e) => e.$2).toList();
    expect(lines.where((l) => l.startsWith('연결 실패')), hasLength(1));
    expect(lines, contains('연결 다시 시도'));
  });

  test('꽂은 뒤 USB 허용을 거부하면 다시 묻지 않고 실패를 보인다', () async {
    app.transport.connectFailures.add(
      const PtpTransportException('USB 사용을 허용하지 않았습니다', refused: true),
    );

    await app.session.connectAfterAttach(
      settle: Duration.zero,
      retryAfter: Duration.zero,
    );

    expect(app.session.connected, isFalse);
    expect(app.session.connectFailure, 'USB 사용을 허용하지 않았습니다');
    final lines = app.session.log.entries.map((e) => e.$2).toList();
    expect(lines, isNot(contains('연결 다시 시도')));
  });

  test('다시 시도도 실패하면 그 실패를 화면에 보인다', () async {
    app.transport.connectFailures.addAll(const [
      PtpTransportException('첫 실패'),
      PtpTransportException('둘째 실패'),
    ]);

    await app.session.connectAfterAttach(
      settle: Duration.zero,
      retryAfter: Duration.zero,
    );

    expect(app.session.connectFailure, '둘째 실패');
  });

  test('다시 연결해 읽으면 지난번과 달라진 원시 값을 기록에 남긴다', () async {
    await app.session.connect();
    app.session.markDisconnected();
    // A value the app does not show, changed on the camera in between.
    app.transport.slots[3]![0xD1A0] = Uint8List.fromList([0x02, 0x00]);

    await app.session.connect();

    final lines = app.session.log.entries.map((e) => e.$2);
    expect(lines.where((l) => l.contains('값 바뀜')), [
      contains('C3 0xD1A0 값 바뀜:'),
    ]);
    expect(lines.last, endsWith('→ 0200'));
  });

  test('마지막으로 읽은 C1–C7 을 기억하고, 연결이 끊기면 잊는다', () async {
    await app.session.connect();
    expect(app.session.lastSlots, hasLength(7), reason: '연결하면 바로 읽는다');

    final read = await app.session.readSlots();
    expect(app.session.lastSlots, read);
    expect(read, hasLength(7));

    await app.session.backupFromCamera();
    expect(app.session.lastSlots, isNot(same(read)), reason: '백업도 새로 읽은 것');

    app.session.markDisconnected();
    expect(app.session.lastSlots, isNull);
  });

  test('작업이 도는 동안 다른 작업은 시작하지 않고 이유를 돌려준다', () async {
    await app.session.connect();
    final gate = Completer<void>();
    final first = app.session.run('첫 작업', () => gate.future);
    var ran = false;

    final refused = await app.session.run('둘째 작업', () async => ran = true);

    expect(refused, CameraSession.busyMessage);
    expect(ran, isFalse);
    expect(app.session.busy, isTrue, reason: '첫 작업은 아직 돈다');
    gate.complete();
    expect(await first, isNull);
    expect(app.session.busy, isFalse);
  });

  test('카메라에 닿지 못하면 기억한 C1–C7 도 잊는다', () async {
    await app.session.connect();
    await app.session.readSlots();
    app.transport.failure = const PtpTransportException('카메라가 연결되지 않았다');

    await app.session.run('읽기', app.session.readSlots);

    expect(app.session.lastSlots, isNull);
  });

  test('카메라에 닿지 못해 작업이 실패하면 연결 안 됨으로 돌아간다', () async {
    await app.session.connect();
    app.transport.failure = const PtpTransportException('카메라가 연결되지 않았다');

    final failure = await app.session.run(
      '읽기',
      () => app.session.camera.readAllSlots(),
    );

    expect(failure, '카메라가 연결되지 않았다');
    expect(app.session.connected, isFalse);
    expect(app.transport.disconnects, 1, reason: '플랫폼 쪽 세션도 닫는다');
  });

  test('연결을 잃으면 그 카메라와 이유를 기억하고, 다시 연결하면 잊는다', () async {
    expect(app.session.lost, isNull, reason: '처음부터 없던 카메라는 잃은 것이 아니다');
    await app.session.connect();
    app.transport.failure = const PtpTransportException('USB 연결이 끊어졌습니다');

    await app.session.run('읽기', app.session.readSlots);

    expect(app.session.lost, (model: 'X-T5', reason: 'USB 연결이 끊어졌습니다'));
    app.transport.failure = null;
    await app.session.connect();
    expect(app.session.lost, isNull);

    app.session.markDisconnected();
    expect(app.session.lost, (model: 'X-T5', reason: '카메라 연결이 끊겼습니다'));
  });

  test('저장 뒤 다시 읽은 값이 쓴 값과 다르면 속성마다 불일치를 로그에 남긴다', () {
    final result = SlotWriteResult(
      slot: 7,
      written: const [0xD19D],
      values: {
        0xD19D: Uint8List.fromList([15, 0]),
      },
      warnings: const [],
      elapsed: Duration.zero,
    );
    final after = SlotSnapshot(
      slot: 7,
      name: 'C7',
      props: {
        0xD19D: Uint8List.fromList([99, 0]),
      },
    );

    app.session.checkWrite([result], [after]);

    expect(app.session.log.entries.last.$2, 'C7 D19D: 저장 확인 불일치');
  });

  test('거부되거나 다르게 읽힌 값은 슬롯과 필드 이름으로 실패 이유를 돌려준다', () {
    final results = [
      SlotWriteResult(
        slot: 2,
        written: const [0xD19D],
        values: {
          0xD19D: Uint8List.fromList([15, 0]),
          0xD195: Uint8List.fromList([1, 0]),
        },
        warnings: const ['D195: 거부 (0x201d)'],
        elapsed: Duration.zero,
      ),
      SlotWriteResult(
        slot: 3,
        written: const [],
        values: {FujiProp.presetName: encodePtpString('Night')},
        warnings: const ['D18D: 거부 (0x201c)'],
        elapsed: Duration.zero,
      ),
    ];
    final after = [
      SlotSnapshot(
        slot: 2,
        name: 'C2',
        props: {
          0xD19D: Uint8List.fromList([99, 0]),
        },
      ),
      SlotSnapshot(slot: 3, name: 'C3', props: const {}),
    ];

    expect(
      app.session.checkWrite(results, after),
      '일부 설정값을 저장하지 못했습니다: C2 그레인 효과, 하이라이트 · C3 이름',
    );
  });

  test('모든 값을 받아들이고 같게 읽히면 실패 이유가 없다', () {
    final result = SlotWriteResult(
      slot: 7,
      written: const [0xD19D],
      values: {
        0xD19D: Uint8List.fromList([15, 0]),
      },
      warnings: const [],
      elapsed: Duration.zero,
    );
    final after = SlotSnapshot(
      slot: 7,
      name: 'C7',
      props: {
        0xD19D: Uint8List.fromList([15, 0]),
      },
    );

    expect(app.session.checkWrite([result], [after]), isNull);
  });

  test('카메라가 거부한 속성은 다시 읽기 전에 로그에 남긴다', () {
    const result = SlotWriteResult(
      slot: 7,
      written: [],
      values: {},
      warnings: ['D19C: 거부 (0x201d)'],
      elapsed: Duration.zero,
    );

    app.session.logWriteWarnings([result]);

    expect(app.session.log.entries.last.$2, 'C7 D19C: 거부 (0x201d)');
  });

  test('모르는 예외로 끝나도 기억한 C1–C7 을 잊고, 실패로 기록해 돌려준다', () async {
    await app.session.connect();

    final failure = await app.session.run(
      '읽기',
      () async => throw StateError('뜻밖'),
    );

    expect(failure, contains('뜻밖'));
    expect(app.session.lastSlots, isNull);
    expect(app.session.busy, isFalse);
    expect(app.session.log.entries.last.$2, startsWith('읽기 실패'));
  });

  test('이름이나 값을 읽지 못한 슬롯이 있으면 백업하지 않고 쓰기를 막는다', () async {
    await app.session.connect();
    app.backups.directory.createSync(recursive: true);
    app.transport.unsupported.addAll([FujiProp.presetName, 0xD1A1]);

    await expectLater(
      app.session.backupFromCamera(),
      throwsA(
        isA<SlotWriteException>().having(
          (e) => e.message,
          'message',
          startsWith('백업할 설정값을 읽지 못했습니다: C1 이름, 고감도 노이즈 감소 · C2'),
        ),
      ),
    );
    expect(app.backups.directory.listSync(), isEmpty);
  });

  test('연결 전에는 알림을 받아도 로그를 남기지 않는다', () {
    app.session.markDisconnected();

    expect(app.session.log.entries, isEmpty);
  });
}
