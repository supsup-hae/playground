import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/dial_geometry.dart';

void main() {
  const highlight = DialGeometry(min: -2, max: 4, step: 0.5);
  const clarity = DialGeometry(min: -5, max: 5, step: 1);
  const mono = DialGeometry(min: -18, max: 18, step: 1);

  test('값 범위를 300° 에 편다: 끝 값이 가운데(0)에서 150° 떨어진다', () {
    expect(highlight.degreesPerUnit, 37.5);
    expect(clarity.degreesPerUnit, 30);
    expect(highlight.markAngle(4), 150);
    expect(highlight.markAngle(-2), -75);
  });

  test('판은 고른 값이 왼쪽(9시) 인덱스에 오도록 돈다', () {
    expect(highlight.discRotation(0), -90);
    expect(highlight.discRotation(2), -90 - 75);
    expect(highlight.markAngle(2) + highlight.discRotation(2), -90);
  });

  group('valueAfterTurn', () {
    test('판을 시계 방향으로 돌리면 작은 값, 반대면 큰 값이 인덱스로 온다', () {
      expect(highlight.valueAfterTurn(0, 37.5), -1);
      expect(highlight.valueAfterTurn(0, -37.5), 1);
    });

    test('칸에 맞추고 범위 밖으로 나가지 않는다', () {
      expect(highlight.valueAfterTurn(0, -25), 0.5, reason: '0.67칸 → 0.5');
      expect(highlight.valueAfterTurn(0, -1000), 4);
      expect(highlight.valueAfterTurn(0, 1000), -2);
    });
  });

  test('snap 은 칸에 맞추고 범위 안으로 자른다', () {
    expect(highlight.snap(1.3), 1.5);
    expect(highlight.snap(9), 4);
    expect(clarity.snap(-7), -5);
  });

  group('숫자 간격', () {
    test('반지름 36 에서 숫자 사이가 17px 이상이 되는 가장 작은 정수 간격', () {
      expect(highlight.labelValues(radius: 36), [-2, -1, 0, 1, 2, 3, 4]);
      expect(clarity.labelValues(radius: 36), [
        -5,
        -4,
        -3,
        -2,
        -1,
        0,
        1,
        2,
        3,
        4,
        5,
      ]);
      expect(mono.labelValues(radius: 36), [-18, -12, -6, 0, 6, 12, 18]);
    });

    test('눈금은 칸마다, 숫자를 적는 값은 큰 눈금', () {
      final ticks = highlight.ticks(radius: 36);
      expect(ticks, hasLength(13));
      expect(ticks.where((t) => t.major).map((t) => t.value), [
        -2,
        -1,
        0,
        1,
        2,
        3,
        4,
      ]);
    });
  });
}
