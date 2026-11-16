import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';

/// Option names and ranges as the official X-T5 owner's manual writes them
/// (IMAGE QUALITY SETTING, still photography):
/// https://fujifilm-dsc.com/en/manual/x-t5/menu_shooting/image_quality_setting/
void main() {
  List<String> names(String id) => [
    for (final (_, name) in (fieldById[id]! as ChoiceField).choices) name,
  ];

  test('필름 시뮬레이션은 매뉴얼 순서와 표기다', () {
    expect(names('filmSimulation'), [
      'PROVIA/STANDARD',
      'Velvia/VIVID',
      'ASTIA/SOFT',
      'CLASSIC CHROME',
      'REALA ACE',
      'PRO Neg. Hi',
      'PRO Neg. Std',
      'CLASSIC Neg.',
      'NOSTALGIC Neg.',
      'ETERNA/CINEMA',
      'ETERNA BLEACH BYPASS',
      'ACROS',
      'ACROS+Ye FILTER',
      'ACROS+R FILTER',
      'ACROS+G FILTER',
      'MONOCHROME',
      'MONOCHROME+Ye FILTER',
      'MONOCHROME+R FILTER',
      'MONOCHROME+G FILTER',
      'SEPIA',
    ]);
  });

  test('효과는 OFF·WEAK·STRONG, 그레인은 세기와 크기', () {
    for (final id in ['colorChrome', 'colorChromeFxBlue', 'smoothSkin']) {
      expect(names(id), ['OFF', 'WEAK', 'STRONG'], reason: id);
    }
    expect(names('grain'), [
      'OFF',
      'WEAK, SMALL',
      'STRONG, SMALL',
      'WEAK, LARGE',
      'STRONG, LARGE',
    ]);
  });

  test('화이트밸런스는 매뉴얼 순서와 표기다(WHITE PRIORITY 는 코드를 몰라 뺀다)', () {
    expect(names('whiteBalance'), [
      'AUTO',
      'AMBIENCE PRIORITY',
      'CUSTOM 1',
      'CUSTOM 2',
      'CUSTOM 3',
      'COLOR TEMPERATURE',
      'DAYLIGHT',
      'SHADE',
      'FLUORESCENT LIGHT-1',
      'FLUORESCENT LIGHT-2',
      'FLUORESCENT LIGHT-3',
      'INCANDESCENT',
      'UNDERWATER',
    ]);
  });

  test('다이내믹 레인지는 AUTO 와 100·200·400 이고 AUTO 는 800 이다', () {
    expect(names('dynamicRange'), ['AUTO', 'DR100', 'DR200', 'DR400']);
    expect(fieldById['dynamicRange']!.display(800), 'AUTO');
  });

  test('눈금 범위는 매뉴얼과 같다', () {
    ({double min, double max, double step}) range(String id) =>
        switch (fieldById[id]!) {
          ScaleField(:final min, :final max, :final step) ||
          TableField(
            :final min,
            :final max,
            :final step,
          ) => (min: min, max: max, step: step),
          ChoiceField() => throw StateError(id),
        };
    expect(range('highlight'), (min: -2, max: 4, step: 0.5));
    expect(range('shadow'), (min: -2, max: 4, step: 0.5));
    expect(range('color'), (min: -4, max: 4, step: 1));
    expect(range('sharpness'), (min: -4, max: 4, step: 1));
    expect(range('noiseReduction'), (min: -4, max: 4, step: 1));
    expect(range('clarity'), (min: -5, max: 5, step: 1));
    expect(range('colorTemperature'), (min: 2500, max: 10000, step: 10));
  });
}
