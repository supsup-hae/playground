import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/import/recipe_text_parser.dart';

String _hex(int code, int width) =>
    '0x${code.toRadixString(16).toUpperCase().padLeft(width, '0')}';

void main() {
  group('필름 시뮬레이션 표기 변형', () {
    const table = <int, List<String>>{
      0x01: [
        'PROVIA/Standard',
        'Provia',
        'PROVIA',
        'provia',
        'Standard',
        'PROVIA STANDARD',
        'PR0VIA',
        '프로비아',
        '스탠다드',
      ],
      0x02: ['Velvia/Vivid', 'VELVIA', 'Vivid', '벨비아', '비비드'],
      0x03: ['ASTIA/Soft', 'Astia', 'Soft', '아스티아', '소프트'],
      0x0B: [
        'Classic Chrome',
        'CLASSIC CHROME',
        'ClassicChrome',
        'Classic-Chrome',
        '클래식 크롬',
        '클래식크롬',
      ],
      0x14: [
        'REALA ACE',
        'Reala Ace',
        'RealaAce',
        'Reala',
        '리얼라 에이스',
        '리얼라에이스',
      ],
      0x04: [
        'PRO Neg. Hi',
        'Pro Neg Hi',
        'PRO Neg.Hi',
        'ProNeg Hi',
        'Pro Negative Hi',
        'PRO Neg. High',
        '프로 네가 하이',
        '프로네가 하이',
      ],
      0x05: [
        'PRO Neg. Std',
        'PRO Neg.Std',
        'Pro Neg Standard',
        'Pro Negative Standard',
        '프로 네가 스탠다드',
        '프로 네가 스탠더드',
      ],
      0x11: [
        'Classic Neg.',
        'CLASSIC Neg.',
        'Classic Negative',
        'ClassicNeg',
        'Classic Nega',
        '클래식 네거티브',
        '클래식 네가',
        '클래식 네가티브',
        '클래식 네그',
      ],
      0x13: [
        'Nostalgic Neg.',
        'NOSTALGIC Neg.',
        'Nostalgic Negative',
        'Nostalgic',
        '노스탤직 네거티브',
        '노스탤직 네가',
      ],
      0x10: [
        'ETERNA/Cinema',
        'Eterna',
        'ETERNA CINEMA',
        'Cinema',
        '이터나',
        '시네마',
      ],
      0x12: [
        'ETERNA BLEACH BYPASS',
        'Eterna Bleach Bypass',
        'Bleach Bypass',
        'EterNa Bleach-Bypass',
        '이터나 블리치 바이패스',
        '블리치바이패스',
      ],
      0x0C: ['ACROS', 'Acros', '아크로스'],
      0x0D: [
        'ACROS + Ye Filter',
        'Acros+Ye',
        'Acros + Yellow',
        'ACROS+Y',
        'Acros Ye',
        '아크로스+Ye',
      ],
      0x0E: [
        'ACROS + R Filter',
        'Acros+R',
        'Acros Red',
        'Acros + Red Filter',
        '아크로스+R',
      ],
      0x0F: ['ACROS + G Filter', 'Acros+G', 'Acros Green', '아크로스+G'],
      0x06: [
        'Monochrome',
        'MONOCHROME',
        'Black & White',
        'Black and White',
        'B&W',
        'Mono',
        '모노크롬',
        '흑백',
      ],
      0x07: [
        'Monochrome + Ye Filter',
        'Monochrome+Ye',
        'B&W+Ye',
        'Black & White + Ye Filter',
        'Mono+Ye',
        '모노크롬+Ye',
      ],
      0x08: ['Monochrome + R Filter', 'B&W + R', 'Monochrome Red', '모노크롬+R'],
      0x09: ['Monochrome + G Filter', 'B&W+G', 'Monochrome Green', '모노크롬+G'],
      0x0A: ['Sepia', 'SEPIA', '세피아'],
    };

    table.forEach((code, names) {
      for (final name in names) {
        test('$name → ${_hex(code, 2)}', () {
          expect(parseRecipeText(['Film Simulation: $name']), {
            'filmSimulation': code.toDouble(),
          });
        });
      }
    });
  });

  group('화이트밸런스 표기 변형', () {
    const table = <int, List<String>>{
      0x0002: ['Auto', 'AUTO', 'AWB', '오토', '자동'],
      0x8021: ['Ambience Priority', 'Auto Ambience Priority', '주변광 우선'],
      0x0004: ['Daylight', 'DAYLIGHT', 'Sunny', 'Fine', '맑음', '일광'],
      0x8006: ['Shade', 'SHADE', '그늘'],
      0x8001: ['Fluorescent Light-1', 'Fluorescent 1', 'FL1', '형광등 1', '형광등1'],
      0x8002: ['Fluorescent Light-2', 'Fluorescent 2', '형광등 2'],
      0x8003: ['Fluorescent Light-3', 'Fluorescent 3', '형광등 3'],
      0x0006: ['Incandescent Light', 'Incandescent', 'Tungsten', '백열등'],
      0x0008: ['Underwater', 'UNDERWATER', '수중'],
    };

    table.forEach((code, names) {
      for (final name in names) {
        test('$name → ${_hex(code, 4)}', () {
          expect(parseRecipeText(['White Balance: $name']), {
            'whiteBalance': code.toDouble(),
          });
        });
      }
    });
  });

  test('Film Sim 축약 항목 이름을 읽는다', () {
    expect(parseRecipeText(['Film Sim: Classic Neg.']), {
      'filmSimulation': 0x11,
    });
  });

  test('FILM SIMULATION 대문자 항목 이름과 하이픈 구분자를 읽는다', () {
    expect(parseRecipeText(['FILM SIMULATION - Classic Negative']), {
      'filmSimulation': 0x11,
    });
  });

  test('한국어 항목 이름 필름 시뮬레이션 을 읽는다', () {
    expect(parseRecipeText(['필름 시뮬레이션: 클래식 네가']), {'filmSimulation': 0x11});
  });

  test('한 줄에 필름 시뮬레이션과 그레인이 함께 있으면 둘 다 읽는다', () {
    expect(
      parseRecipeText([
        'Film Simulation: Classic Negative  Grain Effect: Weak, Small',
      ]),
      {'filmSimulation': 0x11, 'grain': 2},
    );
  });

  test('색온도 표기는 화이트밸런스 코드와 색온도 값을 함께 읽는다', () {
    expect(parseRecipeText(['White Balance: Color Temperature 5500K']), {
      'whiteBalance': 0x8007,
      'colorTemperature': 5500.0,
    });
  });
}
