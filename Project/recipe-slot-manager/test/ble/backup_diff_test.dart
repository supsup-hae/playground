import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ble/backup_diff.dart';

void main() {
  test('같으면 차이가 없다', () {
    expect(diffRanges([1, 2, 3], [1, 2, 3]), isEmpty);
  });

  test('가까운 차이는 한 묶음, 먼 차이는 따로', () {
    final a = List.filled(40, 0);
    final b = List.of(a)
      ..[2] = 1
      ..[5] = 1
      ..[30] = 9;

    final ranges = diffRanges(a, b);

    expect([for (final r in ranges) r.offset], [2, 30]);
    expect(ranges.first.b, [1, 0, 0, 1]);
    expect(ranges.last.a, [0]);
    expect(describeRange(ranges.last), '0x001E  1 bytes  00 → 09');
  });

  test('길이가 다르면 넘치는 부분이 차이다', () {
    final ranges = diffRanges([1, 2], [1, 2, 3, 4]);

    expect(ranges.single.offset, 2);
    expect(ranges.single.a, isEmpty);
    expect(ranges.single.b, [3, 4]);
  });
}
