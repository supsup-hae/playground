import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_scale.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/util/step_value.dart';

/// 칸 수가 노브에 맞는 눈금 값. 색온도(K, 751칸)는 눈금자로 둔다.
bool usesDial(RecipeField field) => switch (field) {
  ScaleField(unit: '') || TableField() => true,
  _ => false,
};

/// The value a field starts at when first set: the first pickable choice, or
/// 0 on a scale (its middle when 0 is out of range).
double fieldStartValue(RecipeField field) => switch (field) {
  ChoiceField() => field.pickable().first.$1.toDouble(),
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
    this.showLabel = true,
    this.beside = false,
    this.onCleared,
  });

  /// Clears the value: the picked choice tapped again, or the dial's centre
  /// button. Null keeps a choice picked and resets a dial to [resetValue].
  final VoidCallback? onCleared;

  /// See [DialKnob.beside].
  final bool beside;

  final RecipeField field;

  /// Null while nothing is set: choices show none picked, and a dial rests
  /// at [fieldStartValue] until it is touched.
  final double? value;
  final ValueChanged<double> onChanged;
  final double? resetValue;

  /// Shows the field name above choices. Value plates already name it.
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final label = field.englishLabel;
    return switch (field) {
      ChoiceField(id: 'filmSimulation', :final choices) => FilmPicker(
        choices: choices,
        value: value,
        onChanged: onChanged,
        onUnpick: onCleared,
      ),
      final ChoiceField choice => KnobSelector<double>(
        label: label,
        showLabel: showLabel,
        grid: !AppBreakpoints.isCompact(context),
        options: [
          for (final (code, name) in choice.pickable(value))
            (code.toDouble(), name),
        ],
        value: value,
        onChanged: onChanged,
        onUnpick: onCleared,
      ),
      ScaleField(:final min, :final max, :final step) ||
      TableField(:final min, :final max, :final step) =>
        usesDial(field)
            ? DialKnob(
                label: label,
                value: value ?? fieldStartValue(field),
                unset: value == null,
                beside: beside,
                min: min,
                max: max,
                step: step,
                format: field.display,
                resetValue: resetValue ?? fieldStartValue(field),
                onReset: onCleared,
                onChanged: onChanged,
              )
            : DialScale(
                label: label,
                value: value ?? fieldStartValue(field),
                min: min,
                max: max,
                step: step,
                format: field.display,
                onChanged: onChanged,
              ),
    };
  }
}

/// Film simulation picker (Figma 23:162): a Color/B&W toggle over the films of
/// that kind. The toggle only changes which films show; the value changes
/// when a film is tapped.
class FilmPicker extends StatefulWidget {
  const FilmPicker({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.onUnpick,
  });

  final List<(int, String)> choices;

  /// See [KnobSelector.onUnpick].
  final VoidCallback? onUnpick;

  /// Null while no film is set.
  final double? value;
  final ValueChanged<double> onChanged;

  @override
  State<FilmPicker> createState() => _FilmPickerState();
}

class _FilmPickerState extends State<FilmPicker> {
  late var _mono = _isMono(widget.value);

  static bool _isMono(double? value) =>
      value != null && monochromeSimulations.contains(value.toInt());

  @override
  void didUpdateWidget(FilmPicker old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) _mono = _isMono(widget.value);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        KnobSelector<bool>(
          label: '컬러·흑백',
          showLabel: false,
          equalWidths: true,
          options: const [(false, 'Color'), (true, 'B&W')],
          value: _mono,
          onChanged: (mono) => setState(() => _mono = mono),
        ),
        KnobSelector<double>(
          label: '필름 시뮬레이션',
          showLabel: false,
          // Films line up in even columns on a wide window.
          grid: !AppBreakpoints.isCompact(context),
          options: [
            for (final (code, name) in widget.choices)
              if (monochromeSimulations.contains(code) == _mono)
                (code.toDouble(), name),
          ],
          value: widget.value,
          onChanged: widget.onChanged,
          onUnpick: widget.onUnpick,
        ),
      ],
    );
  }
}
