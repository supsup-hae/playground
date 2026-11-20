import 'dart:typed_data';

import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';

/// Tags [decodeFujiRecipe] reads, plus ImageCount (0x1438) for `readPhotoInfo`.
const _usedTags = {
  0x1001, 0x1002, 0x1003, 0x1005, 0x100A, 0x100E, 0x100F, //
  0x1040, 0x1041, 0x1047, 0x1048, 0x1049, 0x104A, 0x104B, 0x104C, 0x104E,
  0x1401, 0x1403, 0x1438,
};

/// Tag → values of a Fuji MakerNote, for [_usedTags] only. The u32 after the
/// 8-byte `FUJIFILM` is the IFD position; positions count from the MakerNote
/// start and the byte order is always little endian.
Map<int, List<int>> readFujiTags(Uint8List makerNote) {
  if (makerNote.length < 12 ||
      String.fromCharCodes(makerNote.sublist(0, 8)) != 'FUJIFILM') {
    throw const ImportException('후지필름 카메라로 찍은 사진이 아닙니다');
  }
  final view = ByteData.sublistView(makerNote);
  final entries = readIfd(
    view,
    view.getUint32(8, Endian.little),
    Endian.little,
  );
  return {
    for (final tag in _usedTags)
      if (entries[tag] case final entry?)
        tag: ifdValues(view, entry, Endian.little),
  };
}

// Tag mappings below follow the ExifTool FujiFilm tag table and await
// verification against sample X-T5 JPEGs.

/// FilmMode (0x1401) to color film simulation code.
const _filmModes = {
  0x000: 0x01,
  0x200: 0x02,
  0x400: 0x02,
  0x120: 0x03,
  0x500: 0x05,
  0x501: 0x04,
  0x600: 0x0B,
  0x700: 0x10,
  0x800: 0x11,
  0x900: 0x12,
  0xA00: 0x13,
  0xB00: 0x14,
};

/// Saturation(0x1003) 의 흑백 값 → 필름 시뮬레이션 코드.
const _monochromes = {
  0x300: 0x06,
  0x301: 0x08,
  0x302: 0x07,
  0x303: 0x09,
  0x310: 0x0A,
  0x500: 0x0C,
  0x501: 0x0E,
  0x502: 0x0D,
  0x503: 0x0F,
};

/// Saturation(0x1003) 의 컬러 값 → 레시피 컬러.
const _colors = {
  0x000: 0,
  0x080: 1,
  0x100: 2,
  0x0C0: 3,
  0x0E0: 4,
  0x180: -1,
  0x400: -2,
  0x4C0: -3,
  0x4E0: -4,
};

const _sharpness = {
  0x00: -4,
  0x01: -3,
  0x02: -2,
  0x82: -1,
  0x03: 0,
  0x84: 1,
  0x04: 2,
  0x05: 3,
  0x06: 4,
};

const _noiseReduction = {
  0x000: 0,
  0x180: 1,
  0x100: 2,
  0x1C0: 3,
  0x1E0: 4,
  0x280: -1,
  0x200: -2,
  0x2C0: -3,
  0x2E0: -4,
};

/// WhiteBalance (0x1002) to recipe WB code. White Priority Auto (0x001) is
/// omitted from [recipeFields].
const _whiteBalances = {
  0x000: 0x0002,
  0x002: 0x8021,
  0x100: 0x0004,
  0x200: 0x8006,
  0x300: 0x8001,
  0x301: 0x8002,
  0x302: 0x8003,
  0x400: 0x0006,
  0x600: 0x0008,
  0xFF0: 0x8007,
};

/// Effect strength (0 Off, 32 Weak, 64 Strong) to recipe choice code.
const _effects = {0: 1, 32: 2, 64: 3};

/// Raw value per WhiteBalanceFineTune step (to be verified with sample files).
const _wbShiftUnit = 20;

/// Decodes recipe values from Fuji MakerNote tags, omitting unmapped values
/// and missing tags.
Map<String, double> decodeFujiRecipe(Map<int, List<int>> tags) {
  int? tag(int code, [int index = 0]) {
    final values = tags[code];
    return values == null || values.length <= index ? null : values[index];
  }

  double? lookup(Map<int, int> table, int? raw) =>
      raw == null ? null : table[raw]?.toDouble();

  final saturation = tag(0x1003);
  final monochrome = lookup(_monochromes, saturation);
  final whiteBalance = lookup(_whiteBalances, tag(0x1002));
  final grain = _grain(tag(0x1047), tag(0x104C));
  return {
    if (monochrome != null) ...{
      'filmSimulation': monochrome,
      'monoWarmCool': ?tag(0x1049)?.toDouble(),
      'monoMagentaGreen': ?tag(0x104B)?.toDouble(),
    } else ...{
      'filmSimulation': ?lookup(_filmModes, tag(0x1401)),
      'color': ?lookup(_colors, saturation),
    },
    'sharpness': ?lookup(_sharpness, tag(0x1001)),
    'highlight': ?_tone(tag(0x1041)),
    'shadow': ?_tone(tag(0x1040)),
    'noiseReduction': ?lookup(_noiseReduction, tag(0x100E)),
    'clarity': ?_divided(tag(0x100F), 1000),
    'grain': ?grain,
    'colorChrome': ?lookup(_effects, tag(0x1048)),
    'colorChromeFxBlue': ?lookup(_effects, tag(0x104E)),
    'smoothSkin': ?lookup(_effects, tag(0x104A)),
    'whiteBalance': ?whiteBalance,
    if (whiteBalance == 0x8007) 'colorTemperature': ?tag(0x1005)?.toDouble(),
    'wbShiftRed': ?_divided(tag(0x100A, 0), _wbShiftUnit),
    'wbShiftBlue': ?_divided(tag(0x100A, 1), _wbShiftUnit),
    'dynamicRange': ?tag(0x1403)?.toDouble(),
  };
}

/// 하이라이트·섀도 톤: 원시 값은 −16 이 +1 이다.
double? _tone(int? raw) => _divided(raw, -16);

double? _divided(int? raw, int divisor) => raw == null ? null : raw / divisor;

/// 거칠기(0 끔, 32 약, 64 강)와 크기(16 소, 32 대)로 그레인 선택지를 정한다.
double? _grain(int? roughness, int? size) => switch ((roughness, size)) {
  (0, _) => 1,
  (32, 32) => 4,
  (64, 32) => 5,
  (32, _) => 2,
  (64, _) => 3,
  _ => null,
};
