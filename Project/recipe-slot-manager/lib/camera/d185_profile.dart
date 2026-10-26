import 'dart:typed_data';

import 'package:recipe_slot_manager/recipe/recipe_fields.dart';

/// RAW 현상 프로필(속성 0xD185)의 매개변수 칸 → 레시피 필드.
///
/// 출처: FilmKit(MIT) `src/profile/d185.ts`. X100VI 에서 확인되었고 X-T5 에서는 확인되지 않았다.
/// 값 인코딩은 슬롯 속성과 같다. 모노 WC·MG 와 노출 보정은 칸이 확인되지 않아 다루지 않는다.
const d185Slots = {
  'dynamicRange': 6,
  'filmSimulation': 8,
  'grain': 9,
  'colorChrome': 10,
  'smoothSkin': 11,
  'whiteBalance': 12,
  'wbShiftRed': 13,
  'wbShiftBlue': 14,
  'colorTemperature': 15,
  'highlight': 16,
  'shadow': 17,
  'color': 18,
  'sharpness': 19,
  'noiseReduction': 20,
  'colorChromeFxBlue': 25,
  'clarity': 27,
};

/// [base] 프로필을 복사해 [values] 중 칸이 있고 범위 안이며 지금 필름 시뮬레이션에서 의미
/// 있는 필드만 고친다. 고치지 않은 칸은 RAF 의 EXIF 값으로 현상된다.
///
/// 형식: 첫 u16 이 매개변수 개수 n, 마지막 n × 4 바이트가 int32(리틀 엔디언) 배열.
Uint8List patchD185(Uint8List base, Map<String, double> values) {
  final (count, start) =
      _layout(base) ??
      (throw FormatException('D185 프로필 ${base.length}바이트: 매개변수 칸이 들어가지 않음'));
  final patched = Uint8List.fromList(base);
  final view = ByteData.sublistView(patched);
  final lowered = loweredDynamicRange(base, values['dynamicRange']);
  for (final MapEntry(:key, :value) in values.entries) {
    final slot = d185Slots[key];
    final field = fieldById[key];
    if (slot == null || field == null || slot >= count) continue;
    if (!field.accepts(value) || !isApplicable(field, values)) continue;
    final native = key == 'dynamicRange' && lowered != null
        ? lowered
        : _native(field, value);
    view.setInt32(start + slot * 4, native, Endian.little);
  }
  return patched;
}

/// [wanted] DR 이 RAF 를 찍을 때의 DR 보다 높으면 찍을 때의 DR, 아니면 null.
/// 찍을 때보다 높은 DR 로 현상하면 X-T5 는 초록색으로 깨진 결과를 낸다.
int? loweredDynamicRange(Uint8List profile, double? wanted) {
  final shot = shotDynamicRange(profile);
  return shot != null && wanted != null && wanted > shot ? shot : null;
}

/// RAF 를 찍을 때의 다이내믹 레인지(100·200·400). 자동(800 등)이거나 칸이 없으면 null.
int? shotDynamicRange(Uint8List profile) {
  final params = readD185(profile);
  final slot = d185Slots['dynamicRange']!;
  if (slot >= params.length) return null;
  final value = params[slot];
  return const {100, 200, 400}.contains(value) ? value : null;
}

/// [profile] 의 매개변수 칸 값. 형식이 맞지 않으면 빈 목록.
List<int> readD185(Uint8List profile) {
  final (count, start) = _layout(profile) ?? (0, 0);
  final view = ByteData.sublistView(profile);
  return [
    for (var i = 0; i < count; i++) view.getInt32(start + i * 4, Endian.little),
  ];
}

/// 매개변수 개수와 첫 칸의 위치. 첫 u16 이 개수 n 이고 마지막 n × 4 바이트가 칸이다.
(int, int)? _layout(Uint8List profile) {
  if (profile.length < 2) return null;
  final count = ByteData.sublistView(profile).getUint16(0, Endian.little);
  final start = profile.length - count * 4;
  return start < 2 ? null : (count, start);
}

/// 눈금 필드는 부호 있는 정수(×배율), 나머지는 슬롯 속성 값 그대로.
int _native(RecipeField field, double value) => switch (field) {
  ScaleField(:final multiplier) => (value * multiplier).round(),
  _ => field.encode(value),
};
