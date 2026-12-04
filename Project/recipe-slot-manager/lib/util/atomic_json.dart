import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;

/// [json] 을 [file] 에 쓴다. 쓰는 도중 멈춰도 잘린 파일이 남지 않도록 임시 파일에
/// 쓰고 옮긴다. 같은 파일에 동시에 써도 임시 파일이 겹치지 않는다.
Future<File> writeJsonAtomically(File file, Object? json) async {
  await file.parent.create(recursive: true);
  final suffix = Random().nextInt(1 << 32).toRadixString(16);
  final temp = File('${file.path}.$suffix.tmp');
  await temp.writeAsString(
    const JsonEncoder.withIndent('  ').convert(json),
    flush: true,
  );
  return temp.rename(file.path);
}

/// [file] 을 읽어 [parse] 결과를 돌려준다. 파일이 없으면 null. JSON 이 아니거나 [parse] 가
/// [FormatException] 을 던지면, 덮어쓰지 않도록 `<이름>.corrupt-<now>` 로 옮기고 [errors] 에
/// 설명을 더한 뒤 null.
Future<T?> readJsonFile<T>(
  File file,
  T Function(Object? json) parse, {
  required DateTime now,
  required List<String> errors,
}) async {
  if (!await file.exists()) return null;
  try {
    return parse(jsonDecode(await file.readAsString()));
  } on FormatException catch (e) {
    final stamp = now.toUtc().toIso8601String().replaceAll(':', '-');
    final moved = await file.rename('${file.path}.corrupt-$stamp');
    errors.add(
      '${p.basename(file.path)} 읽기 실패, 손상 백업(${p.basename(moved.path)})으로 이동: '
      '${e.message}',
    );
    return null;
  }
}

/// JSON 맵의 선택 문자열 칸. 없거나 null 이면 null, 문자열이 아니면 [FormatException].
String? optionalJsonString(
  Map<Object?, Object?> json,
  String key,
  String errorMessage,
) => switch (json[key]) {
  null => null,
  final String value => value,
  final other => throw FormatException(errorMessage, other),
};

/// Optional `latitude`, `longitude` of a JSON map. Null when both are null;
/// [FormatException] when only one is there, either is not a number, or the
/// point is outside ±90, ±180 (NaN and infinity included).
({double latitude, double longitude})? optionalGeoPoint(
  Map<Object?, Object?> json,
  String errorMessage,
) => switch ((json['latitude'], json['longitude'])) {
  (null, null) => null,
  // `<=` is false for NaN, so NaN fails too.
  (final num latitude, final num longitude)
      when latitude.abs() <= 90 && longitude.abs() <= 180 =>
    (latitude: latitude.toDouble(), longitude: longitude.toDouble()),
  final other => throw FormatException(errorMessage, other),
};

/// ISO 8601 문자열을 UTC 시각으로. 형식이 아니면 [FormatException].
DateTime parseUtcDateTime(String text, [String errorMessage = '날짜 형식 오류']) =>
    (DateTime.tryParse(text) ?? (throw FormatException(errorMessage, text)))
        .toUtc();

/// JSON 맵의 선택 ISO 8601 UTC 시각 칸.
DateTime? optionalUtcDateTime(
  Map<Object?, Object?> json,
  String key,
  String errorMessage,
) => switch (json[key]) {
  null => null,
  final String text => parseUtcDateTime(text, errorMessage),
  final other => throw FormatException(errorMessage, other),
};

/// 2자리 0 채움 문자열 (`05`).
String padTwo(int value) => value.toString().padLeft(2, '0');

/// UTC 시간대 오프셋 문자열 (`+09:00`, `-05:00`).
String formatUtcOffset(Duration offset) {
  final minutes = offset.inMinutes.abs();
  final sign = offset.isNegative ? '-' : '+';
  return '$sign${padTwo(minutes ~/ 60)}:${padTwo(minutes % 60)}';
}
