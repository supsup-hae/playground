import 'package:flutter_test/flutter_test.dart';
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
    expect(app.session.log.entries.last.$2, '카메라 연결이 끊겼습니다');

    await app.session.connect();
    expect(app.session.connected, isTrue);
  });

  test('카메라에 닿지 못해 작업이 실패하면 연결 안 됨으로 돌아간다', () async {
    await app.session.connect();
    app.transport.failure = const PtpTransportException('카메라가 연결되지 않았다');

    final failure = await app.session.run(
      '불러오기',
      () => app.session.camera.readAllSlots(),
    );

    expect(failure, '카메라가 연결되지 않았다');
    expect(app.session.connected, isFalse);
  });

  test('연결 전에는 알림을 받아도 로그를 남기지 않는다', () {
    app.session.markDisconnected();

    expect(app.session.log.entries, isEmpty);
  });
}
