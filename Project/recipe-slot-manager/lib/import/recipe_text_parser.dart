/// OCR 로 읽은 글자 줄에서 레시피 값을 찾는다. 영어(레시피 사이트 카드)와 한국어(SNS)
/// 이름을 읽고, 한 줄에 여러 항목이 있어도 된다. 읽지 못한 항목은 빠진다.
///
/// 돌려주는 값은 읽은 그대로라서 범위·선택지 검사는 하지 않는다 (`acceptedValues` 가 한다).
Map<String, double> parseRecipeText(List<String> lines) =>
    parseRecipeLines(lines).values;

/// What [parseRecipeLines] read: the values and, for each value, the index of
/// the line it came from.
typedef RecipeTextRead = ({
  List<String> lines,
  Map<String, double> values,
  Map<String, int> lineOf,
});

/// [parseRecipeText] that also says which line each value came from, so the
/// import screen can link a value to its source line.
RecipeTextRead parseRecipeLines(List<String> lines) {
  // 이름 뒤에 `:` 가 붙은 항목을 먼저 쓴다. 제목 줄의 낱말("Color Recipe 2")은 밀린다.
  final explicit = <String, (double, int)>{};
  final loose = <String, (double, int)>{};
  for (final (index, line) in lines.indexed) {
    for (final segment in _normalize(line).split(_segmentSplit)) {
      for (final (key, text) in _labelled(segment)) {
        final target = text.trimLeft().startsWith(':') ? explicit : loose;
        for (final MapEntry(key: id, :value) in _readValue(key, text).entries) {
          target.putIfAbsent(id, () => (value, index));
        }
      }
    }
  }
  final read = {...loose, ...explicit};
  final values = {for (final e in read.entries) e.key: e.value.$1};
  final lineOf = {for (final e in read.entries) e.key: e.value.$2};
  // 크기를 따로 적은 줄("Grain Size: Large")은 세기에 합친다. 끔이면 크기는 뜻이 없다.
  final large = values.remove(_grainSize) == 1;
  lineOf.remove(_grainSize);
  if (values['grain'] case final grain?
      when large && (grain == 2 || grain == 3)) {
    values['grain'] = grain + 2;
  }
  return (lines: lines, values: values, lineOf: lineOf);
}

/// 필드가 아니라 그레인 세기와 합쳐지는 크기 항목. 크게 1, 작게 0.
const _grainSize = 'grainSize';

final _segmentSplit = RegExp(r'[/|]');
final _minusVariants = RegExp('[−–—]');
final _latinChar = RegExp('[a-z]');
final _ocrZeroMistake = RegExp(r'(?<=[+\-.\d])o|o(?=[.\d])');
final _halfFraction = RegExp(r'([+-]?)(\d*)½');
final _signedNumber = RegExp(r'([+-]?)\s?(\d+(?:\.\d+)?)');
final _nonNameChar = RegExp('[^a-z0-9+&가-힣]');
final _drValue = RegExp(r'(?:^|[^\d])(100|200|400)(?!\d)');
final _kelvinValue = RegExp(r'(\d{4,5})\s*k');
final _monoWcAfter = RegExp(r'(?:wc|warm)\s*:?\s*([+-]?\d+)');
final _monoMgAfter = RegExp(r'(?:mg|magenta)\s*:?\s*([+-]?\d+)');
final _redShiftAfter = RegExp(r'(?<![a-z])(?:red|r|레드|빨강)\s*:?\s*([+-]?\d+)');
final _redShiftBefore = RegExp(r'([+-]?\d+)\s*(?:red|r|레드|빨강)(?![a-z])');
final _blueShiftAfter = RegExp(r'(?<![a-z])(?:blue|b|블루|파랑)\s*:?\s*([+-]?\d+)');
final _blueShiftBefore = RegExp(r'([+-]?\d+)\s*(?:blue|b|블루|파랑)(?![a-z])');

/// 항목 이름 별칭 → 필드 id. `wbShift`·`mono` 는 두 필드를 함께 읽는 이름이다.
const _labels = {
  'filmSimulation': [
    'film simulation',
    'film sim',
    'simulation',
    '필름 시뮬레이션',
    '필름시뮬레이션',
    '필름 시뮬',
  ],
  'grain': ['grain effect', 'grain', '그레인 효과', '그레인'],
  _grainSize: ['grain size', '그레인 크기', '그레인 사이즈'],
  'colorChromeFxBlue': [
    'color chrome fx blue',
    'colour chrome fx blue',
    'color chrome effect blue',
    'color chrome blue',
    'fx blue',
    '컬러 크롬 fx 블루',
    '컬러크롬 fx 블루',
    '컬러 크롬 블루',
    '컬러크롬 블루',
  ],
  'colorChrome': [
    'color chrome effect',
    'colour chrome effect',
    'color chrome',
    'colour chrome',
    '컬러 크롬 효과',
    '컬러 크롬',
    '컬러크롬',
  ],
  'smoothSkin': ['smooth skin effect', 'smooth skin', '스무스 스킨'],
  // "Color Temperature 5500K" 의 color 가 색농도 이름으로 잡히지 않도록 WB 이름으로 먼저 받는다.
  'whiteBalance': [
    'white balance',
    'wb',
    '화이트 밸런스',
    '화이트밸런스',
    'color temperature',
    'colour temperature',
    'color temp',
    '색온도',
  ],
  'wbShift': ['white balance shift', 'wb shift', '화이트 밸런스 시프트'],
  'dynamicRange': [
    'dynamic range',
    'd-range',
    'dr',
    '다이내믹 레인지',
    '다이나믹 레인지',
    '다이내믹레인지',
    '다이나믹레인지',
  ],
  'highlight': [
    'highlight tone',
    'highlights',
    'highlight',
    '하이라이트 톤',
    '하이라이트',
  ],
  'shadow': [
    'shadow tone',
    'shadows',
    'shadow',
    '섀도 톤',
    '섀도우',
    '섀도',
    '쉐도우',
    '쉐도',
  ],
  'color': ['color', 'colour', 'saturation', '컬러', '색농도', '채도'],
  'sharpness': ['sharpness', 'sharpening', '샤프니스', '선명도'],
  'noiseReduction': [
    'high iso noise reduction',
    'high iso nr',
    'noise reduction',
    'nr',
    '고감도 nr',
    '노이즈 리덕션',
    '노이즈 감소',
    '노이즈',
  ],
  'clarity': ['clarity', '클래리티', '명료도'],
  'mono': [
    'monochromatic color',
    'monochrome color',
    'mono color',
    '모노크롬 컬러',
    '모노 컬러',
  ],
};

/// 긴 별칭부터 맞춰 본다 ("color chrome" 이 "color" 보다 먼저).
final _aliases = [
  for (final MapEntry(:key, :value) in _labels.entries)
    for (final alias in value) (alias, key),
]..sort((a, b) => b.$1.length.compareTo(a.$1.length));

String _normalize(String line) => line
    .toLowerCase()
    .replaceAll(_minusVariants, '-')
    .replaceAll('＋', '+')
    .replaceAll('：', ':');

bool _isLatin(String char) => _latinChar.hasMatch(char);

/// [segment] 에서 항목 이름을 찾아 (필드 id, 다음 이름 전까지의 값 글자) 로 나눈다.
List<(String, String)> _labelled(String segment) {
  final found = <(int, int, String)>[];
  var i = 0;
  while (i < segment.length) {
    final match = _aliases.where((a) => _labelAt(segment, i, a.$1)).firstOrNull;
    if (match == null) {
      i++;
      continue;
    }
    found.add((i, i + match.$1.length, match.$2));
    i += match.$1.length;
  }
  return [
    for (var n = 0; n < found.length; n++)
      (
        found[n].$3,
        segment.substring(
          found[n].$2,
          n + 1 < found.length ? found[n + 1].$1 : segment.length,
        ),
      ),
  ];
}

/// 라틴 글자 별칭은 낱말 경계에서만 맞춘다 ("sunrise" 안의 "nr" 은 이름이 아니다).
bool _labelAt(String text, int start, String alias) {
  if (!text.startsWith(alias, start)) return false;
  final end = start + alias.length;
  if (_isLatin(alias[0]) && start > 0 && _isLatin(text[start - 1])) {
    return false;
  }
  if (_isLatin(alias[alias.length - 1]) &&
      end < text.length &&
      _isLatin(text[end])) {
    return false;
  }
  return true;
}

Map<String, double> _readValue(String key, String text) => switch (key) {
  // 필름 이름에는 숫자가 없으므로 OCR 이 o 를 0 으로 읽은 것을 되돌린다 ("PR0VIA").
  'filmSimulation' => {
    key: ?_pick(text.replaceAll('0', 'o'), _filmSimulations),
  },
  'grain' => {key: ?_grain(text)},
  _grainSize => {key: ?_grainSizeValue(text)},
  'colorChrome' || 'colorChromeFxBlue' || 'smoothSkin' => {key: ?_effect(text)},
  'dynamicRange' => {key: ?_dynamicRange(text)},
  'whiteBalance' => {..._whiteBalance(text), ..._wbShift(text)},
  'wbShift' => _wbShift(text),
  'mono' => {
    'monoWarmCool': ?_after(text, _monoWcAfter),
    'monoMagentaGreen': ?_after(text, _monoMgAfter),
  },
  _ => {key: ?_number(text)},
};

/// 숫자 자리에서 OCR 이 섞는 글자를 바로잡고 첫 부호 붙은 숫자를 읽는다.
double? _number(String text) {
  final fixed = text
      .replaceAllMapped(_ocrZeroMistake, (_) => '0')
      .replaceAllMapped(
        _halfFraction,
        (m) => '${m[1]}${m[2]!.isEmpty ? '0' : m[2]}.5',
      );
  final match = _signedNumber.firstMatch(fixed);
  if (match == null) return null;
  final number = double.parse(match[2]!);
  return match[1] == '-' ? -number : number;
}

/// [pattern] 의 첫 번째 그룹에 매칭된 부호 붙은 정수.
double? _after(String text, RegExp pattern) {
  final match = pattern.firstMatch(text);
  return match == null ? null : double.parse(match[1]!);
}

/// 이름 맞추기용으로 글자만 남긴다. 대소문자·띄어쓰기·마침표·하이픈·괄호·쉼표 차이를 없앤다
/// ("Classic Neg." · "CLASSIC NEG" · "ClassicNeg" · "classic-neg" 가 같다). `+`·`&` 는 필터와
/// B&W 에 쓰여 남긴다.
String _squeeze(String text) => text.toLowerCase().replaceAll(_nonNameChar, '');

/// 별칭 표의 이름을 [_squeeze] 해 둔다.
Map<String, int> _squeezed(Map<String, int> aliases) => {
  for (final MapEntry(:key, :value) in aliases.entries) _squeeze(key): value,
};

/// [choices]([_squeezed] 한 표) 의 별칭 중 [text] 에 들어 있는 가장 긴 것의 코드.
double? _pick(String text, Map<String, int> choices) {
  final value = _squeeze(text);
  String? best;
  for (final alias in choices.keys) {
    if (value.contains(alias) && alias.length > (best?.length ?? 0)) {
      best = alias;
    }
  }
  return best == null ? null : choices[best]!.toDouble();
}

/// 흑백 계열 이름 [bases] 와 필터(+Ye·+R·+G, Yellow·Red·Green 등)를 붙인 별칭.
Map<String, int> _withFilters(
  List<String> bases, {
  required int plain,
  required int yellow,
  required int red,
  required int green,
}) => {
  for (final base in bases) ...{
    base: plain,
    for (final joiner in ['+', ''])
      for (final (names, code) in [
        (['ye', 'y', 'yellow', '옐로', '노랑'], yellow),
        (['r', 'red', '레드', '빨강'], red),
        (['g', 'green', '그린', '초록'], green),
      ])
        for (final name in names) '$base$joiner$name': code,
  },
};

/// PRO Neg. Hi·Std 의 앞말과 뒷말 조합.
Map<String, int> _proNeg() => {
  for (final prefix in [
    'pro neg',
    'pro negative',
    'pro nega',
    '프로 네가',
    '프로 네거티브',
    '프로 네가티브',
  ]) ...{
    for (final hi in ['hi', 'high', '하이']) '$prefix$hi': 0x04,
    for (final std in ['std', 'standard', '스탠다드', '스탠더드']) '$prefix$std': 0x05,
  },
};

/// 필름 시뮬레이션 별칭. 카메라 메뉴·공식 사양(PROVIA/Standard, Velvia/Vivid, ASTIA/Soft,
/// ETERNA/Cinema, Black & White 등)·레시피 사이트·한국어 표기를 받는다.
final _filmSimulations = _squeezed({
  for (final name in ['provia', '프로비아', 'standard', '스탠다드']) name: 0x01,
  for (final name in ['velvia', '벨비아', 'vivid', '비비드']) name: 0x02,
  for (final name in ['astia', '아스티아', 'soft', '소프트']) name: 0x03,
  ..._proNeg(),
  ..._withFilters(
    [
      'monochrome',
      'mono',
      'black & white',
      'black and white',
      'b&w',
      '모노크롬',
      '흑백',
    ],
    plain: 0x06,
    yellow: 0x07,
    red: 0x08,
    green: 0x09,
  ),
  for (final name in ['sepia', '세피아']) name: 0x0A,
  for (final name in ['classic chrome', '클래식 크롬']) name: 0x0B,
  ..._withFilters(
    ['acros', '아크로스'],
    plain: 0x0C,
    yellow: 0x0D,
    red: 0x0E,
    green: 0x0F,
  ),
  for (final name in ['eterna', '이터나', 'cinema', '시네마']) name: 0x10,
  for (final name in [
    'classic neg',
    'classic negative',
    '클래식 네가',
    '클래식 네거티브',
    '클래식 네그',
  ])
    name: 0x11,
  for (final name in ['eterna bleach bypass', 'bleach bypass', '블리치 바이패스'])
    name: 0x12,
  for (final name in [
    'nostalgic',
    'nostalgic neg',
    'nostalgic negative',
    '노스탤직',
    '노스탤직 네가',
    '노스탤직 네거티브',
  ])
    name: 0x13,
  for (final name in ['reala', 'reala ace', '리얼라', '리얼라 에이스']) name: 0x14,
});

bool _hasAny(String text, List<String> words) => words.any(text.contains);

double? _effect(String text) {
  if (_hasAny(text, ['off', '끔', '없음', 'none'])) return 1;
  if (_hasAny(text, ['weak', 'low', '약'])) return 2;
  if (_hasAny(text, ['strong', 'high', '강'])) return 3;
  return null;
}

/// 끔 1, 약·소 2, 강·소 3, 약·대 4, 강·대 5. 크기가 없으면 작게로 본다.
double? _grain(String text) {
  if (_hasAny(text, ['off', '끔', '없음', 'none'])) return 1;
  final strong = _hasAny(text, ['strong', '강']);
  final weak = _hasAny(text, ['weak', '약']);
  if (strong == weak) return null;
  final large = _hasAny(text, ['large', 'big', '대', '크게']);
  return (strong ? 3 : 2) + (large ? 2 : 0);
}

double? _grainSizeValue(String text) {
  if (_hasAny(text, ['large', 'big', '대', '크게'])) return 1;
  if (_hasAny(text, ['small', '소', '작게'])) return 0;
  return null;
}

double? _dynamicRange(String text) {
  // "D-Range Priority" is another setting; its AUTO is not DR AUTO.
  if (text.contains('priority')) return null;
  if (_hasAny(text, ['auto', '오토', '자동'])) return 800;
  final match = _drValue.firstMatch(text);
  return match == null ? null : double.parse(match[1]!);
}

/// WB 모드 별칭. 형광등 1·2·3 의 Daylight·Warm White·Cool White 대응은 후지필름 다른
/// 기종 설명서의 순서를 따른 것이고 X-T5 에서 확인하지 못했다.
final _whiteBalanceModes = _squeezed({
  for (final name in ['auto', 'awb', '오토', '자동']) name: 0x0002,
  for (final name in ['ambience', '주변광']) name: 0x8021,
  for (final name in ['daylight', 'sunny', 'fine', '맑음', '일광', '태양광'])
    name: 0x0004,
  for (final name in ['shade', 'cloudy', '그늘', '흐림']) name: 0x8006,
  for (final (n, code, kind) in [
    (1, 0x8001, 'daylight'),
    (2, 0x8002, 'warm white'),
    (3, 0x8003, 'cool white'),
  ]) ...{
    'fluorescent $n': code,
    'fluorescent light $n': code,
    'fl$n': code,
    '형광등 $n': code,
    'fluorescent $kind': code,
    'fluorescent light $kind': code,
  },
  for (final name in ['incandescent', 'tungsten', '백열']) name: 0x0006,
  for (final name in ['underwater', '수중']) name: 0x0008,
});

/// WB 모드. 색온도(`5600K`)면 색온도 모드와 그 값. 흰색 우선 오토는 필드 표에 없어 뺀다.
Map<String, double> _whiteBalance(String text) {
  final kelvin = _kelvinValue.firstMatch(text);
  if (kelvin != null) {
    return {
      'whiteBalance': 0x8007,
      'colorTemperature': double.parse(kelvin[1]!),
    };
  }
  if (_hasAny(text, ['white priority', '화이트 우선', '흰색 우선'])) return {};
  final mode = _pick(text, _whiteBalanceModes);
  return {'whiteBalance': ?mode};
}

/// `+2 red & -4 blue`, `r+2 b-4`, `레드 +2 블루 -4`.
Map<String, double> _wbShift(String text) {
  double? shift(RegExp afterPattern, RegExp beforePattern) {
    final after = afterPattern.firstMatch(text);
    if (after != null) return double.parse(after[1]!);
    final before = beforePattern.firstMatch(text);
    return before == null ? null : double.parse(before[1]!);
  }

  return {
    'wbShiftRed': ?shift(_redShiftAfter, _redShiftBefore),
    'wbShiftBlue': ?shift(_blueShiftAfter, _blueShiftBefore),
  };
}
