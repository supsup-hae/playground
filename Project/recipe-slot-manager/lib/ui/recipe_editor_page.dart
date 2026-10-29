import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_knob_painter.dart';
import 'package:recipe_slot_manager/design/dial_scale.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/util/step_value.dart';

/// 레시피 하나를 편집한다. 값을 정하지 않은 필드는 "카메라 값 유지"다.
/// 지금 필름 시뮬레이션·WB 에서 의미 없는 필드는 숨기고, 저장할 때도 뺀다.
class RecipeEditorPage extends StatefulWidget {
  const RecipeEditorPage({
    super.key,
    required this.library,
    required this.recipe,
    required this.isNew,
    this.note,
  });

  final LibraryStore library;
  final Recipe recipe;
  final bool isNew;

  /// 화면 위에 보일 안내 (가져온 출처와 읽은 항목 수).
  final String? note;

  @override
  State<RecipeEditorPage> createState() => _RecipeEditorPageState();
}

class _RecipeEditorPageState extends State<RecipeEditorPage> {
  late var _name = widget.recipe.name;
  late var _tags = widget.recipe.tags.join(', ');
  late final _values = Map<String, double>.of(widget.recipe.values);

  void _set(RecipeField field, double? value) => setState(() {
    if (value == null) {
      _values.remove(field.id);
    } else {
      _values[field.id] = value;
    }
  });

  Future<void> _save() async {
    final name = _name.trim();
    final saved = await widget.library.saveRecipe(
      widget.recipe.copyWith(
        name: name.isEmpty ? widget.recipe.name : name,
        tags: [
          for (final tag in _tags.split(','))
            if (tag.trim().isNotEmpty) tag.trim(),
        ],
        values: {
          for (final MapEntry(:key, :value) in _values.entries)
            if (isApplicable(fieldById[key]!, _values)) key: value,
        },
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    if (!mounted) return;
    final navigator = Navigator.of(context)..pop();
    // 레시피는 어느 슬롯에도 쓸 수 있으므로 C1–C7 점이 차례로 모두 켜진다.
    showSavePopup(
      navigator.overlay!.context,
      big: saved.name,
      sans: true,
      sweep: true,
      done: widget.isNew ? '저장' : '수정 완료',
    );
  }

  Future<void> _delete() async {
    await widget.library.deleteRecipe(widget.recipe.id);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? '새 레시피' : '레시피 편집'),
        actions: [
          if (!widget.isNew)
            IconButton(
              tooltip: '삭제',
              onPressed: _delete,
              icon: const Icon(AppIcons.trash),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: FilledButton(onPressed: _save, child: const Text('저장')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          if (widget.note case final note?)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Text(
                note,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            ),
          TextFormField(
            key: const ValueKey('recipe-name'),
            initialValue: _name,
            maxLength: FujiProp.presetNameMaxLength,
            decoration: const InputDecoration(labelText: '이름'),
            onChanged: (v) => _name = v,
          ),
          TextFormField(
            initialValue: _tags,
            decoration: const InputDecoration(labelText: '태그 (쉼표로 구분)'),
            onChanged: (v) => _tags = v,
          ),
          const SizedBox(height: AppSpacing.xl),
          ..._fieldEditors(),
        ],
      ),
    );
  }

  /// 필드 표 순서대로 편집기를 놓는다. 이어지는 다이얼 필드는 카드 묶음 하나로 모은다.
  List<Widget> _fieldEditors() {
    final editors = <Widget>[];
    var dials = <Widget>[];
    void flushDials() {
      if (dials.isEmpty) return;
      editors.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: dials,
          ),
        ),
      );
      dials = [];
    }

    for (final field in recipeFields) {
      if (!isApplicable(field, _values)) continue;
      if (_usesDial(field)) {
        dials.add(
          _DialCard(
            key: ValueKey('dial-${field.id}'),
            field: field,
            value: _values[field.id],
            glintDelay: Duration(milliseconds: 700 * dials.length),
            onChanged: (v) => _set(field, v),
          ),
        );
        continue;
      }
      flushDials();
      editors.add(
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: _FieldEditor(
            field: field,
            value: _values[field.id],
            onChanged: (v) => _set(field, v),
          ),
        ),
      );
    }
    flushDials();
    return editors;
  }

  /// 칸 수가 노브에 맞는 눈금 값. 색온도(K, 751칸)는 눈금자로 둔다.
  static bool _usesDial(RecipeField field) => switch (field) {
    ScaleField(unit: '') || TableField() => true,
    _ => false,
  };
}

/// 다이얼 필드 하나. 값을 정하지 않았으면 "카메라 설정 유지" 와 설정 단추를 보인다.
class _DialCard extends StatelessWidget {
  const _DialCard({
    super.key,
    required this.field,
    required this.value,
    required this.glintDelay,
    required this.onChanged,
  });

  /// 360px 휴대폰에서도 한 줄에 두 장이 들어가는 폭.
  static const width = 150.0;

  final RecipeField field;
  final double? value;
  final Duration glintDelay;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final (min, max, step) = switch (field) {
      ScaleField(:final min, :final max, :final step) => (min, max, step),
      TableField(:final min, :final max, :final step) => (min, max, step),
      ChoiceField() => throw StateError('선택지는 다이얼이 아니다'),
    };
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(4, AppSpacing.md, 4, AppSpacing.sm),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.line),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: value == null
          ? Column(
              children: [
                Text(
                  field.englishLabel.toUpperCase(),
                  style: AppType.dialLabel,
                ),
                SizedBox(
                  height: DialKnobMetrics.boxSize.height,
                  child: const Center(
                    child: Text(
                      '카메라 설정 유지',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  ),
                ),
                TextButton(
                  key: ValueKey('set-${field.id}'),
                  onPressed: () => onChanged(_FieldEditor._initialValue(field)),
                  child: const Text('설정'),
                ),
              ],
            )
          : Stack(
              children: [
                DialKnob(
                  label: field.englishLabel,
                  value: value,
                  min: min,
                  max: max,
                  step: step,
                  format: field.display,
                  resetValue: _FieldEditor._initialValue(field),
                  glintDelay: glintDelay,
                  onChanged: onChanged,
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: IconButton(
                    tooltip: '카메라 설정 유지',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onChanged(null),
                    icon: const Icon(AppIcons.x, size: 16),
                  ),
                ),
              ],
            ),
    );
  }
}

class _FieldEditor extends StatelessWidget {
  const _FieldEditor({
    required this.field,
    required this.value,
    required this.onChanged,
  });

  final RecipeField field;
  final double? value;
  final ValueChanged<double?> onChanged;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    if (value == null) {
      return Row(
        children: [
          Expanded(child: Text(field.label)),
          const Text('카메라 설정 유지', style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(width: AppSpacing.sm),
          TextButton(
            key: ValueKey('set-${field.id}'),
            onPressed: () => onChanged(_initialValue(field)),
            child: const Text('설정'),
          ),
        ],
      );
    }
    final editor = switch (field) {
      ChoiceField(:final choices) => KnobSelector<double>(
        label: field.label,
        options: [for (final (code, name) in choices) (code.toDouble(), name)],
        value: value,
        onChanged: onChanged,
      ),
      ScaleField(:final min, :final max, :final step) => DialScale(
        label: field.label,
        value: value,
        min: min,
        max: max,
        step: step,
        format: field.display,
        onChanged: onChanged,
      ),
      TableField(:final min, :final max, :final step) => DialScale(
        label: field.label,
        value: value,
        min: min,
        max: max,
        step: step,
        format: field.display,
        onChanged: onChanged,
      ),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: editor),
        IconButton(
          tooltip: '카메라 설정 유지',
          onPressed: () => onChanged(null),
          icon: const Icon(AppIcons.x, size: 18),
        ),
      ],
    );
  }

  /// "설정"을 누를 때의 시작 값: 선택지는 첫 항목, 눈금은 0(범위 밖이면 가운데).
  static double _initialValue(RecipeField field) => switch (field) {
    ChoiceField(:final choices) => choices.first.$1.toDouble(),
    ScaleField(:final min, :final max, :final step) =>
      min <= 0 && max >= 0
          ? 0
          : snapToStep((min + max) / 2, min: min, max: max, step: step),
    TableField() => 0,
  };
}
