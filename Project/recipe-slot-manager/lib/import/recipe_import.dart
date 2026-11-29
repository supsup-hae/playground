import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';

/// 레시피를 가져온 곳.
enum ImportSource {
  cameraSlot('카메라 사용자 설정'),
  exif('EXIF'),
  text('이미지 텍스트');

  const ImportSource(this.label);

  final String label;
}

/// 가져오기 실패. 화면은 [message] 를 그대로 보인다.
final class ImportException implements Exception {
  const ImportException(this.message);

  final String message;

  @override
  String toString() => 'ImportException: $message';
}

/// 필드 표에 있고 범위·선택지 안이며, 지금 필름 시뮬레이션에서 의미 있는 값만 남긴다.
Map<String, double> acceptedValues(Map<String, double> values) {
  final known = {
    for (final MapEntry(:key, :value) in values.entries)
      if (fieldById[key]?.accepts(value) ?? false) key: value,
  };
  return {
    for (final MapEntry(:key, :value) in known.entries)
      if (isApplicable(fieldById[key]!, known)) key: value,
  };
}

/// Whether [a] and [b] set the same camera values: the same fields kept by
/// [acceptedValues], with the same values (-0.0 and 0.0 are one value).
bool sameRecipeValues(Map<String, double> a, Map<String, double> b) {
  Map<String, double> canonical(Map<String, double> values) => {
    for (final MapEntry(:key, :value) in acceptedValues(values).entries)
      key: value + 0.0,
  };
  final x = canonical(a);
  final y = canonical(b);
  return x.length == y.length &&
      x.entries.every((e) => y.containsKey(e.key) && y[e.key] == e.value);
}

/// 아직 저장하지 않은 새 레시피와 편집 화면에 보일 안내 문구.
typedef ImportedRecipe = ({Recipe recipe, String note});

/// 가져온 값으로 [ImportedRecipe] 를 만든다.
/// UTF-16 단위로 [FujiProp.presetNameMaxLength] 까지 자른다. 서로게이트 쌍은 가르지 않는다.
String fitPresetName(String name) {
  var end = FujiProp.presetNameMaxLength;
  if (name.length <= end) return name;
  final last = name.codeUnitAt(end - 1);
  if (last >= 0xD800 && last <= 0xDBFF) end--;
  return name.substring(0, end).trimRight();
}

ImportedRecipe importedRecipe({
  required String name,
  required Map<String, double> values,
  required ImportSource source,
}) {
  final accepted = acceptedValues(values);
  // 카메라 슬롯이 받는 길이까지만 쓴다. 파일 이름은 이보다 긴 경우가 많다.
  final trimmed = name.trim();
  final fitted = fitPresetName(trimmed);
  return (
    recipe: Recipe(
      id: newRecipeId(),
      name: fitted.isEmpty ? '가져온 레시피 (${source.label})' : fitted,
      values: accepted,
      updatedAt: DateTime.now().toUtc(),
    ),
    note:
        '${source.label}에서 ${accepted.length}개 항목을 가져왔습니다. '
        '빈칸은 카메라 설정을 유지합니다',
  );
}
