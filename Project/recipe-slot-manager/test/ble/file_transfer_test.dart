import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ble/file_transfer.dart';
import 'package:recipe_slot_manager/ble/fuji_gatt.dart';

import 'fake_ble_link.dart';

void main() {
  test('조각을 이어 붙이고 마지막 조각의 합계를 확인한다', () {
    final wire = Uint8List.fromList(List.generate(300, (i) => i & 0xFF));
    final assembler = FileAssembler();

    for (final chunk in chunksOf(wire)) {
      assembler.add(FileTransfer.parseChunk(chunk));
    }

    expect(assembler.isComplete, isTrue);
    expect(assembler.finish(), wire);
  });

  test('합계가 다르면 FileTransferException', () {
    final wire = Uint8List.fromList(List.filled(10, 3));
    final assembler = FileAssembler()
      ..add(FileTransfer.parseChunk(chunksOf(wire, sum: 1).single));

    expect(assembler.finish, throwsA(isA<FileTransferException>()));
  });

  test('마지막 조각 뒤 조각은 받지 않는다', () {
    final chunk = FileTransfer.parseChunk(
      chunksOf(Uint8List.fromList([1])).single,
    );
    final assembler = FileAssembler()..add(chunk);

    expect(() => assembler.add(chunk), throwsA(isA<FileTransferException>()));
  });

  test('조각 길이가 맞지 않으면 FileTransferException', () {
    expect(
      () => FileTransfer.parseChunk(Uint8List.fromList([0, 0, 9, 0, 0, 0, 1])),
      throwsA(isA<FileTransferException>()),
    );
    expect(
      () => FileTransfer.parseChunk(Uint8List.fromList([0, 0])),
      throwsA(isA<FileTransferException>()),
    );
  });

  test('파일 정보는 이름과 풀린 크기다', () {
    final info = FileTransfer.parseInfo([
      ...'a.dat'.codeUnits,
      ...List.filled(35, 0),
      ...FileTransfer.le32(70000),
    ]);

    expect(info, (name: 'a.dat', size: 70000));
    expect(FileTransfer.parseInfo([1, 2]), isNull);
  });

  test('상태 값은 u16, 한 바이트면 그 바이트', () {
    expect(FileTransfer.stateCode([3, 0]), 3);
    expect(FileTransfer.stateCode([4]), 4);
    expect(FileTransfer.stateCode(null), isNull);
  });

  test('zlib 로 온 설정 파일을 풀고 기종을 읽는다', () {
    final file = settingsFile(model: 'X-T5');
    final wire = Uint8List.fromList(ZLibEncoder().convert(file));

    final settings = SettingsFile.fromWire(wire);

    expect(settings.bytes, file);
    expect(settings.model, 'X-T5');
  });

  test('설정 파일이 아니면 FormatException', () {
    expect(
      () => SettingsFile.fromWire(Uint8List.fromList(List.filled(80, 0x41))),
      throwsFormatException,
    );
  });

  test('응답 값은 넷째 바이트를 0x20 으로 바꾼다', () {
    expect(FujiGatt.ackStatus(Uint8List.fromList([7, 0x96, 0, 0])), [
      7,
      0x96,
      0,
      0x20,
    ]);
    expect(
      () => FujiGatt.ackStatus(Uint8List.fromList([1, 2])),
      throwsFormatException,
    );
  });

  test('앱 이름은 NUL 로 끝나고 30바이트를 넘지 않는다', () {
    expect(FujiGatt.clientNameValue().last, 0);
    expect(FujiGatt.clientNameValue('가' * 20), hasLength(30));
  });

  test('광고 데이터로 보안 방식과 태그를 읽고, 예전 방식 토큰은 버린다', () {
    final secure = FujiAdvert.fromScan({
      'address': 'A',
      'name': null,
      'data': Uint8List.fromList([1, ...'ABCDE'.codeUnits]),
      'bonded': true,
    });
    final legacy = FujiAdvert.fromScan({
      'address': 'B',
      'data': Uint8List.fromList([2, 0xDE, 0xAD, 0xBE, 0xEF]),
    });

    expect(secure.pairing, FujiPairing.secure);
    expect(secure.tag, 'ABCDE');
    expect(secure.bonded, isTrue);
    expect(secure.label, 'ABCDE');
    expect(legacy.pairing, FujiPairing.legacy);
    expect(legacy.tag, isEmpty);
    expect(legacy.label, 'B');
  });
}
