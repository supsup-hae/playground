import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/util/atomic_json.dart';

void main() {
  late Directory root;
  final now = DateTime.utc(2026, 10, 20, 9, 30);

  setUp(() => root = Directory.systemTemp.createTempSync('atomic_json_test'));
  tearDown(() => root.deleteSync(recursive: true));

  int countOf(Object? json) => switch (json) {
    {'count': final int count} => count,
    _ => throw const FormatException('count 없음'),
  };

  test('쓴 파일을 읽어 parse 결과를 돌려준다', () async {
    final file = File(p.join(root.path, 'a.json'));
    await writeJsonAtomically(file, {'count': 3});
    final errors = <String>[];

    expect(await readJsonFile(file, countOf, now: now, errors: errors), 3);
    expect(errors, isEmpty);
  });

  test('파일이 없으면 null, 오류 없음', () async {
    final errors = <String>[];

    final read = await readJsonFile(
      File(p.join(root.path, 'none.json')),
      countOf,
      now: now,
      errors: errors,
    );

    expect(read, isNull);
    expect(errors, isEmpty);
  });

  test('JSON 이 아니거나 parse 가 거부하면 옮기고 이유를 남긴 뒤 null', () async {
    for (final (name, body) in [('broken.json', '{'), ('wrong.json', '{}')]) {
      final file = File(p.join(root.path, name))..writeAsStringSync(body);
      final errors = <String>[];

      final read = await readJsonFile(file, countOf, now: now, errors: errors);

      expect(read, isNull);
      expect(file.existsSync(), isFalse);
      expect(
        File('${file.path}.corrupt-2026-10-20T09-30-00.000Z').existsSync(),
        isTrue,
      );
      expect(errors.single, startsWith('$name 읽기 실패, 손상 백업($name.corrupt-'));
    }
  });

  group('optionalGeoPoint', () {
    test('위도 ±90, 경도 ±180 끝값까지 받는다', () {
      expect(optionalGeoPoint({'latitude': -90, 'longitude': 180}, '오류'), (
        latitude: -90.0,
        longitude: 180.0,
      ));
      expect(optionalGeoPoint({}, '오류'), isNull);
    });

    test('범위 밖이거나 NaN·무한대면 FormatException', () {
      for (final (latitude, longitude) in [
        (90.0001, 0),
        (-91, 0),
        (0, 180.5),
        (0, -181),
        (double.nan, 0),
        (0, double.nan),
        (double.infinity, 0),
        (0, double.negativeInfinity),
      ]) {
        expect(
          () => optionalGeoPoint({
            'latitude': latitude,
            'longitude': longitude,
          }, '오류'),
          throwsFormatException,
          reason: '($latitude, $longitude)',
        );
      }
    });
  });
}
