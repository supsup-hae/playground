import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/import/recipe_text_parser.dart';

/// Recipe images as people share them. Each layout must give every value.
void main() {
  test('한 문단으로 이어 쓴 글: 이름과 값이 줄 끝에서 갈려도 읽는다', () {
    final values = parseRecipeText([
      'Digit Vibrant',
      'Film Simulation: CLASSIC CHROME Dynamic Range: DR400 Grain',
      'Effect: Strong Grain Size: Small Color Chrome Effect: Off Color Chrome',
      'FX Blue: Weak White Balance: 4350K WB Shift: R: +5, B: -7 Highlight:',
      '-2 Shadow: -2 Color: +4 Sharpness: -2 High ISO NR: -4 Clarity: -3',
      'Exposure Compensation: -1/3 EV ~ +1/3 EV',
    ]);

    expect(values, {
      'filmSimulation': 0x0B,
      'dynamicRange': 400,
      'grain': 3,
      'colorChrome': 1,
      'colorChromeFxBlue': 2,
      'whiteBalance': 0x8007,
      'colorTemperature': 4350,
      'wbShiftRed': 5,
      'wbShiftBlue': -7,
      'highlight': -2,
      'shadow': -2,
      'color': 4,
      'sharpness': -2,
      'noiseReduction': -4,
      'clarity': -3,
    });
  });

  test('값 위의 제목 줄을 레시피 이름으로 준다', () {
    String? title(List<String> lines) => parseRecipeLines(lines).title;
    expect(
      title(['Digit Vibrant', 'Film Simulation: CLASSIC CHROME', 'Color: +4']),
      'Digit Vibrant',
    );
    expect(
      title(['www.fujixweekly.com', 'Night Walk', 'Highlight: -2']),
      'Night Walk',
      reason: '주소는 건너뛴다',
    );
    expect(
      title(['Color Recipe 2', 'Highlight: -2']),
      isNull,
      reason: '항목 이름이 든 줄',
    );
    expect(title(['Highlight: -2', 'Digit Vibrant']), isNull, reason: '값 아래 줄');
    expect(title(['Digit Vibrant', '아무 값도 없음']), isNull);
  });

  const card = {
    'filmSimulation': 0x11,
    'dynamicRange': 400,
    'grain': 3,
    'colorChrome': 3,
    'colorChromeFxBlue': 3,
    'whiteBalance': 0x8007,
    'colorTemperature': 6300,
    'wbShiftRed': 2,
    'wbShiftBlue': -6,
    'highlight': -1,
    'shadow': 0,
    'color': 4,
    'sharpness': 1,
    'noiseReduction': -4,
    'clarity': -4,
  };

  test('카드: 같은 줄의 칸이 탭으로 이어져 오고, 타일은 값 줄 아래 이름 줄', () {
    final values = parseRecipeText([
      'Film simulation',
      'DR400',
      'Classic Negative\tDynamic Range',
      'Effects',
      'Grain Effect\tSmall / Strong',
      'Color Chrome Effect\tStrong',
      'Color Chrome FX Blue\tStrong',
      'White Balance\tK6300, +2 Red -6 Blue',
      'ISO / Exposure Comp.\tAuto up to ISO 3200 / 0 to +1',
      'Adjustments',
      '-1\t0\t+4',
      'Highlight\tShadow\tColor',
      '+1\t-4\t-4',
      'Sharpness\tHigh ISO NR\tClarity',
      'Disclaimer: This recipe was developed and tested on the Fujifilm X-T5',
    ]);

    expect(values, card);
  });

  test('카드: 칸이 한 줄씩 따로 와도(값이 이름 위 또는 아래) 읽는다', () {
    final values = parseRecipeText([
      'Film simulation',
      'Classic Negative',
      'DR400',
      'Dynamic Range',
      'Effects',
      'Grain Effect',
      'Small / Strong',
      'Strong',
      'Color Chrome Effect',
      'Color Chrome FX Blue',
      'Strong',
      'White Balance',
      'K6300, +2 Red -6 Blue',
      'Adjustments',
      '-1',
      'Highlight',
      '0',
      'Shadow',
      '+4',
      'Color',
      '+1',
      'Sharpness',
      '-4',
      'High ISO NR',
      '-4',
      'Clarity',
      'Disclaimer: tested on the Fujifilm X-T5',
    ]);

    expect(values, card);
  });

  test('콜론 없는 글: 필름 이름만 있는 줄, Tone Curve H·S, 6100K', () {
    final values = parseRecipeText([
      'CLASSIC CHROME',
      'Grain Effect OFF',
      'Color Chrome Effect STRONG',
      'Color Chrome FX Blue OFF',
      'White Balance 6100K',
      'or SUNNY WB',
      'Dynamic Range 400',
      'Tone Curve H-2 S-2',
      'Color +4',
      'Sharpness -2',
      'High ISO NR -4',
    ]);

    expect(values, {
      'filmSimulation': 0x0B,
      'grain': 1,
      'colorChrome': 3,
      'colorChromeFxBlue': 1,
      'whiteBalance': 0x8007,
      'colorTemperature': 6100,
      'dynamicRange': 400,
      'highlight': -2,
      'shadow': -2,
      'color': 4,
      'sharpness': -2,
      'noiseReduction': -4,
    });
  });

  test('이름 줄이 이어져도 값은 제 이름에만 붙는다', () {
    final values = parseRecipeText(['Film Simulation', 'Highlight', '-2']);

    expect(values, {'highlight': -2});
  });

  test('제목의 숫자나 낱말을 값으로 읽지 않는다', () {
    final values = parseRecipeText(['Standard Recipe Pack 2', 'Highlight']);

    expect(values, isEmpty);
  });
}
