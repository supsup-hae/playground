import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_scale.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/util/step_value.dart';

/// 칸 수가 노브에 맞는 눈금 값. 색온도(K, 751칸)는 눈금자로 둔다.
bool usesDial(RecipeField field) => switch (field) {
  ScaleField(unit: '') || TableField() => true,
  _ => false,
};

/// 값이 없던 필드를 처음 정할 때의 값: 선택지는 첫 항목, 눈금은 0(범위 밖이면 가운데).
double fieldStartValue(RecipeField field) => switch (field) {
  ChoiceField(:final choices) => choices.first.$1.toDouble(),
  ScaleField(:final min, :final max, :final step) =>
    min <= 0 && max >= 0
        ? 0
        : snapToStep((min + max) / 2, min: min, max: max, step: step),
  TableField() => 0,
};

/// 필드 하나의 값을 고르는 편집기. 선택지는 가로 세그먼트, 노브에 맞는 눈금은 다이얼,
/// 칸이 많은 눈금(색온도)은 눈금자다. 다이얼을 두 번 누르면 [resetValue] 로 돌아간다.
class FieldValueEditor extends StatelessWidget {
  const FieldValueEditor({
    super.key,
    required this.field,
    required this.value,
    required this.onChanged,
    this.resetValue,
  });

  final RecipeField field;
  final double value;
  final ValueChanged<double> onChanged;
  final double? resetValue;

  @override
  Widget build(BuildContext context) {
    final label = field.englishLabel;
    return switch (field) {
      ChoiceField(:final choices) => KnobSelector<double>(
        label: label,
        options: [for (final (code, name) in choices) (code.toDouble(), name)],
        value: value,
        onChanged: onChanged,
      ),
      ScaleField(:final min, :final max, :final step) ||
      TableField(:final min, :final max, :final step) =>
        usesDial(field)
            ? DialKnob(
                label: label,
                value: value,
                min: min,
                max: max,
                step: step,
                format: field.display,
                resetValue: resetValue ?? fieldStartValue(field),
                onChanged: onChanged,
              )
            : DialScale(
                label: label,
                value: value,
                min: min,
                max: max,
                step: step,
                format: field.display,
                onChanged: onChanged,
              ),
    };
  }
}
