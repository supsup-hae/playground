import 'dart:typed_data';

import 'package:recipe_slot_manager/import/recipe_import.dart';

/// IFD 항목 하나. [offset] 은 값 바이트의 위치다 (4바이트 이하면 항목 안의 값 자리).
typedef IfdEntry = ({int type, int count, int offset});

const _typeSizes = {
  1: 1,
  2: 1,
  3: 2,
  4: 4,
  5: 8,
  6: 1,
  7: 1,
  8: 2,
  9: 4,
  10: 8,
};

/// EXIF 가 있는 APP1 은 파일 앞 64 KiB 안에 있다. 사진은 넉넉히 앞부분만 읽는다.
const jpegHeadBytes = 256 * 1024;

/// IFD 항목 하나가 가질 수 있는 최대 값 개수. 손상·조작된 EXIF 로 인한 과도한 리스트 할당을 막는다.
const maxIfdValueCount = 65536;

/// Values of all entries in one IFD together. An APP1 segment holds under
/// 64 KiB, so entries that do not share bytes stay well below this; entries
/// that all point at the same bytes would otherwise multiply into gigabytes.
const maxIfdTotalValueCount = 2 * maxIfdValueCount;

const _broken = ImportException('파일이 잘렸거나 EXIF 정보가 손상되었습니다');

/// [view] 의 [ifdAt] 에 있는 IFD 를 읽는다. 값 위치는 [base] 를 더한 [view] 안의 위치다.
Map<int, IfdEntry> readIfd(
  ByteData view,
  int ifdAt,
  Endian endian, {
  int base = 0,
}) {
  if (ifdAt < 0 || ifdAt + 2 > view.lengthInBytes) throw _broken;
  final count = view.getUint16(ifdAt, endian);
  if (ifdAt + 2 + 12 * count > view.lengthInBytes) throw _broken;
  final entries = <int, IfdEntry>{};
  var totalCount = 0;
  for (var i = 0; i < count; i++) {
    final at = ifdAt + 2 + 12 * i;
    final type = view.getUint16(at + 2, endian);
    final valueCount = view.getUint32(at + 4, endian);
    totalCount += valueCount;
    if (valueCount > maxIfdValueCount || totalCount > maxIfdTotalValueCount) {
      throw _broken;
    }
    final size = (_typeSizes[type] ?? 1) * valueCount;
    final offset = size <= 4 ? at + 8 : base + view.getUint32(at + 8, endian);
    if (offset < 0 || offset + size > view.lengthInBytes) throw _broken;
    entries[view.getUint16(at, endian)] = (
      type: type,
      count: valueCount,
      offset: offset,
    );
  }
  return entries;
}

/// [entry] 의 값을 형식(부호 있음·없음, 8·16·32비트)에 맞게 읽는다.
List<int> ifdValues(ByteData view, IfdEntry entry, Endian endian) => [
  for (var i = 0; i < entry.count; i++)
    switch (entry.type) {
      3 => view.getUint16(entry.offset + 2 * i, endian),
      8 => view.getInt16(entry.offset + 2 * i, endian),
      4 => view.getUint32(entry.offset + 4 * i, endian),
      9 => view.getInt32(entry.offset + 4 * i, endian),
      6 => view.getInt8(entry.offset + i),
      _ => view.getUint8(entry.offset + i),
    },
];

/// RATIONAL(5)·SRATIONAL(10) 값. 분모가 0 인 값은 null. 다른 형식이면 깨진 파일로 본다.
List<double?> ifdRationals(ByteData view, IfdEntry entry, Endian endian) {
  if (entry.type != 5 && entry.type != 10) throw _broken;
  return [
    for (var i = 0; i < entry.count; i++)
      _rational(view, entry.offset + 8 * i, endian, signed: entry.type == 10),
  ];
}

double? _rational(
  ByteData view,
  int at,
  Endian endian, {
  required bool signed,
}) {
  final numerator = signed
      ? view.getInt32(at, endian)
      : view.getUint32(at, endian);
  final denominator = signed
      ? view.getInt32(at + 4, endian)
      : view.getUint32(at + 4, endian);
  return denominator == 0 ? null : numerator / denominator;
}

/// [entry] 의 값 바이트 전체 (형식 크기 × 개수).
Uint8List ifdBytes(Uint8List tiff, IfdEntry entry) => Uint8List.sublistView(
  tiff,
  entry.offset,
  entry.offset + (_typeSizes[entry.type] ?? 1) * entry.count,
);

/// ASCII 값. 첫 NUL 앞까지 읽고 앞뒤 공백을 지운다.
String ifdString(Uint8List tiff, IfdEntry entry) {
  final bytes = ifdBytes(tiff, entry);
  final end = bytes.indexOf(0);
  return String.fromCharCodes(end < 0 ? bytes : bytes.sublist(0, end)).trim();
}

/// APP1 Exif 의 TIFF 바이트와 IFD0·Exif·GPS IFD. 값 위치는 모두 [tiff] 기준이다.
typedef Exif = ({
  Uint8List tiff,
  ByteData view,
  Endian endian,
  Map<int, IfdEntry> ifd0,
  Map<int, IfdEntry>? exif,
  Map<int, IfdEntry>? gps,
});

/// JPEG 앞부분에서 APP1 Exif 를 찾아 해석한다.
/// APP1 은 파일 앞 64 KiB 안에 있으므로 파일 전체가 필요하지 않다.
Exif readExif(Uint8List jpeg) {
  if (jpeg.length < 4 || jpeg[0] != 0xFF || jpeg[1] != 0xD8) {
    throw const ImportException('JPEG 파일이 아닙니다');
  }
  var at = 2;
  while (at + 4 <= jpeg.length && jpeg[at] == 0xFF) {
    final marker = jpeg[at + 1];
    if (marker == 0xDA || marker == 0xD9) break;
    // 세그먼트 길이는 길이 필드 2바이트를 포함하므로 2 이상이다.
    final length = jpeg[at + 2] << 8 | jpeg[at + 3];
    final end = at + 2 + length;
    if (length < 2 || end > jpeg.length) throw _broken;
    final body = Uint8List.sublistView(jpeg, at + 4, end);
    if (marker == 0xE1 && _isExif(body)) {
      return _exifIn(Uint8List.sublistView(body, 6));
    }
    at = end;
  }
  throw const ImportException('사진에 EXIF 정보가 없습니다');
}

/// JPEG 앞부분에서 EXIF 썸네일(IFD1 의 JPEG)을 꺼낸다. 없거나, JPEG 이 아니거나, 앞부분에
/// 다 들어 있지 않으면 null.
Uint8List? readExifThumbnail(Uint8List jpeg) =>
    readOrientedExifThumbnail(jpeg)?.bytes;

/// The EXIF thumbnail and the photo's orientation (EXIF 0x0112, 1–8).
///
/// The thumbnail is stored as the sensor saw it and carries no orientation
/// of its own, so a photo shot upright needs it turned ([orientation] 6 or
/// 8). Decoding the whole photo applies the orientation already.
typedef ExifThumbnail = ({Uint8List bytes, int orientation});

/// [readExifThumbnail] with the orientation of the photo it belongs to.
ExifThumbnail? readOrientedExifThumbnail(Uint8List jpeg) {
  try {
    final exif = readExif(jpeg);
    final bytes = _thumbnailIn(exif);
    return bytes == null
        ? null
        : (bytes: bytes, orientation: exifOrientation(exif));
  } on ImportException {
    return null;
  }
}

/// EXIF orientation (0x0112 in IFD0): 1 upright … 8; 1 when missing or out
/// of range.
int exifOrientation(Exif exif) {
  final entry = exif.ifd0[0x0112];
  if (entry == null || entry.count == 0 || entry.type != 3) return 1;
  final value = exif.view.getUint16(entry.offset, exif.endian);
  return value >= 1 && value <= 8 ? value : 1;
}

Uint8List? _thumbnailIn(Exif exif) {
  try {
    final Exif(:tiff, :view, :endian) = exif;
    final ifd0At = view.getUint32(4, endian);
    final next = ifd0At + 2 + 12 * view.getUint16(ifd0At, endian);
    if (next + 4 > view.lengthInBytes) return null;
    final ifd1At = view.getUint32(next, endian);
    if (ifd1At == 0) return null;
    final ifd1 = readIfd(view, ifd1At, endian);
    final (start, length) = (ifd1[0x0201], ifd1[0x0202]);
    if (start == null || length == null) return null;
    final from = _firstUnsigned(view, start, endian);
    final size = _firstUnsigned(view, length, endian);
    if (from == null || size == null) return null;
    final to = from + size;
    if (to > tiff.length || to - from < 2) return null;
    final bytes = Uint8List.sublistView(tiff, from, to);
    return bytes[0] == 0xFF && bytes[1] == 0xD8 ? bytes : null;
  } on ImportException {
    return null;
  }
}

/// First value of a SHORT or LONG [entry]; null for no values or another
/// type, so a signed (negative) position never reaches a slice.
int? _firstUnsigned(ByteData view, IfdEntry entry, Endian endian) =>
    entry.count == 0
    ? null
    : switch (entry.type) {
        3 => view.getUint16(entry.offset, endian),
        4 => view.getUint32(entry.offset, endian),
        _ => null,
      };

/// JPEG 앞부분에서 MakerNote(0x927C) 바이트를 꺼낸다.
Uint8List readMakerNote(Uint8List jpeg) {
  final Exif(:tiff, :exif) = readExif(jpeg);
  if (exif == null) throw const ImportException('사진에 EXIF 정보가 없습니다');
  final makerNote = exif[0x927C];
  if (makerNote == null) {
    throw const ImportException('사진에 제조사 정보(MakerNote)가 없습니다');
  }
  return ifdBytes(tiff, makerNote);
}

bool _isExif(Uint8List body) =>
    body.length >= 6 &&
    String.fromCharCodes(body.sublist(0, 4)) == 'Exif' &&
    body[4] == 0 &&
    body[5] == 0;

Exif _exifIn(Uint8List tiff) {
  if (tiff.length < 8) throw _broken;
  final view = ByteData.sublistView(tiff);
  final endian = switch (String.fromCharCodes(tiff.sublist(0, 2))) {
    'II' => Endian.little,
    'MM' => Endian.big,
    _ => throw _broken,
  };
  final ifd0 = readIfd(view, view.getUint32(4, endian), endian);
  Map<int, IfdEntry>? subIfd(int pointerTag) {
    final pointer = ifd0[pointerTag];
    if (pointer == null) return null;
    if (pointer.count != 1) throw _broken;
    return readIfd(view, ifdValues(view, pointer, endian).first, endian);
  }

  return (
    tiff: tiff,
    view: view,
    endian: endian,
    ifd0: ifd0,
    exif: subIfd(0x8769),
    gps: _orNull(() => subIfd(0x8825)),
  );
}

/// GPS IFD 는 선택 정보라 깨졌으면 없는 것으로 본다.
Map<int, IfdEntry>? _orNull(Map<int, IfdEntry>? Function() read) {
  try {
    return read();
  } on ImportException {
    return null;
  }
}
