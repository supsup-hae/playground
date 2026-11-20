import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

void main() {
  test('카드 값은 DR·H·S·GRAIN·WB 차례이고 DR 글자는 한 번만 쓴다', () {
    final values = {
      'dynamicRange': 400.0,
      'highlight': -1.0,
      'shadow': 2.0,
      'grain': 2.0,
      'whiteBalance': 2.0,
    };

    final shown = slotHighlights(values);

    expect(
      [for (final (label, _) in shown) label],
      ['DR', 'H', 'S', 'GRAIN', 'WB'],
    );
    expect(shown.first, ('DR', '400'));
    expect(shown.last, ('WB', 'AUTO'));
  });

  test('색온도 WB 는 켈빈 값을 보이고, 없는 값은 뺀다', () {
    final values = {
      'whiteBalance': wbColorTemperature.toDouble(),
      'colorTemperature': 5600.0,
    };

    expect(slotHighlights(values), [('WB', '5600K')]);
  });
}
