import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_knob.dart';
import 'package:recipe_slot_manager/design/dial_knob_painter.dart';
import 'package:recipe_slot_manager/design/dial_scale.dart';
import 'package:recipe_slot_manager/design/field_editor.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/delete_with_undo.dart';
import 'package:recipe_slot_manager/ui/formats.dart';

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
  late final _name = TextEditingController(text: widget.recipe.name);
  late var _tags = widget.recipe.tags.join(', ');
  late final _values = Map<String, double>.of(widget.recipe.values);

  /// Saved versions, oldest first. Saving pops the page, so read once.
  late final _versions = widget.isNew
      ? const <RecipeVersion>[]
      : widget.library.versionsOf(widget.recipe.id);

  /// Index into [_versions] of the older version loaded, or null.
  int? _viewing;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String get _savedName {
    final name = _name.text.trim();
    return name.isEmpty ? widget.recipe.name : name;
  }

  /// Values to save: fields that mean nothing for the film/WB are dropped.
  Map<String, double> get _savedValues => {
    for (final MapEntry(:key, :value) in _values.entries)
      if (isApplicable(fieldById[key]!, _values)) key: value,
  };

  /// Saving adds a version only when name or values differ from the last.
  String get _saveLabel {
    final last = _versions.lastOrNull;
    if (widget.isNew ||
        last == null ||
        (last.name == _savedName && mapEquals(last.values, _savedValues))) {
      return '저장';
    }
    return 'v${_versions.length + 1} 저장';
  }

  void _load(int index) => setState(() {
    final version = _versions[index];
    _viewing = index == _versions.length - 1 ? null : index;
    _name.text = version.name;
    _values
      ..clear()
      ..addAll(version.values);
  });

  void _set(RecipeField field, double? value) => setState(() {
    if (value == null) {
      _values.remove(field.id);
    } else {
      _values[field.id] = value;
    }
  });

  Future<void> _save() async {
    final saved = await widget.library.saveRecipe(
      widget.recipe.copyWith(
        name: _savedName,
        tags: [
          for (final tag in _tags.split(','))
            if (tag.trim().isNotEmpty) tag.trim(),
        ],
        values: _savedValues,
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

  Future<void> _delete() => deleteWithUndo(
    context,
    name: widget.recipe.name,
    delete: () => widget.library.deleteRecipe(widget.recipe.id),
    restore: () => widget.library.restoreRecipe(widget.recipe.id),
  );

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
            child: FilledButton(onPressed: _save, child: Text(_saveLabel)),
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
            controller: _name,
            maxLength: FujiProp.presetNameMaxLength,
            decoration: const InputDecoration(labelText: '이름'),
            onChanged: (_) => setState(() {}),
          ),
          TextFormField(
            initialValue: _tags,
            decoration: const InputDecoration(labelText: '태그 (쉼표로 구분)'),
            onChanged: (v) => _tags = v,
          ),
          const SizedBox(height: AppSpacing.xl),
          ..._fieldEditors(),
          if (_versions.isNotEmpty)
            _VersionList(versions: _versions, viewing: _viewing, onPick: _load),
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
      if (usesDial(field)) {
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
                  onPressed: () => onChanged(fieldStartValue(field)),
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
                  resetValue: fieldStartValue(field),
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
            onPressed: () => onChanged(fieldStartValue(field)),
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
}

/// Versions, newest first. Each row shows what changed from the version
/// before it; the current version has a red dot. Tap a row to load it.
class _VersionList extends StatelessWidget {
  const _VersionList({
    required this.versions,
    required this.viewing,
    required this.onPick,
  });

  final List<RecipeVersion> versions;
  final int? viewing;
  final ValueChanged<int> onPick;

  static const _numeric = TextStyle(
    fontFamily: AppType.dialFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.6,
  );

  @override
  Widget build(BuildContext context) {
    return PlateCard(
      title: 'VERSIONS',
      child: Column(
        children: [
          for (var i = versions.length - 1; i >= 0; i--)
            _row(context, i, i == 0 ? const [] : _changes(i)),
        ],
      ),
    );
  }

  /// (label, before, after) from the version before [i] to [i].
  List<(String, String, String)> _changes(int i) {
    final (prev, cur) = (versions[i - 1], versions[i]);
    String shown(RecipeField f, double? v) => v == null ? '—' : f.display(v);
    return [
      if (prev.name != cur.name) ('NAME', prev.name, cur.name),
      for (final f in recipeFields)
        if (prev.values[f.id] != cur.values[f.id])
          (
            f.englishLabel.toUpperCase(),
            shown(f, prev.values[f.id]),
            shown(f, cur.values[f.id]),
          ),
    ];
  }

  Widget _row(
    BuildContext context,
    int i,
    List<(String, String, String)> changes,
  ) {
    final picked = viewing == i;
    final current = i == versions.length - 1;
    final first = changes.firstOrNull;
    final at = formatMonthDayTime(versions[i].savedAt.toLocal());
    return Semantics(
      button: true,
      selected: picked,
      label: [
        'v${i + 1}',
        at,
        if (first != null) '${first.$1} ${first.$2} → ${first.$3}',
        if (current) '지금 버전',
      ].join(', '),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => onPick(i),
        child: Container(
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 40),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: picked ? AppColors.selectedTint : null,
            border: Border(
              top: const BorderSide(color: AppColors.divider),
              left: BorderSide(
                color: picked ? AppColors.accent : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 34,
                child: Text(
                  'v${i + 1}',
                  style: AppType.dialValue.copyWith(
                    fontSize: 18,
                    color: picked
                        ? Colors.white
                        : current
                        ? AppColors.accent
                        : AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Text(at, style: _numeric.copyWith(color: AppColors.textMuted)),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Text(
                  first == null
                      ? ''
                      : '${first.$1}   ${first.$2} → ${first.$3}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _numeric,
                ),
              ),
              if (changes.length > 1)
                Text(
                  '+${changes.length - 1}',
                  style: _numeric.copyWith(color: AppColors.textMuted),
                ),
              if (current) ...[
                const SizedBox(width: AppSpacing.sm),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.accent,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(dimension: 8),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
