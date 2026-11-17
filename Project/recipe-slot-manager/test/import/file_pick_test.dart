import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/import/file_pick.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('test/photos');

  void reply(Future<Object?> Function(MethodCall call) handler) =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, handler);

  tearDown(() => reply((_) async => null));

  test('갤러리에서 고른 사진의 이름(확장자 제외)과 바이트를 돌려준다', () async {
    MethodCall? seen;
    reply((call) async {
      seen = call;
      return {
        'name': 'DSCF0042.JPG',
        'bytes': Uint8List.fromList([1, 2, 3]),
      };
    });

    final picked = await pickFromGallery(64, channel: channel);

    expect(seen?.method, 'pickImage');
    expect(seen?.arguments, {'length': 64});
    expect(picked?.name, 'DSCF0042');
    expect(picked?.bytes, [1, 2, 3]);
  });

  test('고르지 않고 닫으면 null', () async {
    reply((_) async => <String, Object>{});

    expect(await pickFromGallery(64, channel: channel), isNull);
  });

  test('열지 못하면 까닭과 함께 ImportException', () async {
    reply((_) async => throw PlatformException(code: 'io', message: '없음'));

    await expectLater(
      pickFromGallery(64, channel: channel),
      throwsA(
        isA<ImportException>().having(
          (e) => e.message,
          'message',
          '사진을 열지 못했습니다: 없음',
        ),
      ),
    );
  });
}
