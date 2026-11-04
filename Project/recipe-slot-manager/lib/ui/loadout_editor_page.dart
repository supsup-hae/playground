import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// 세트 하나를 편집한다: 이름과, 슬롯 C1–C7 마다 넣을 레시피(비우면 카메라 그대로).
/// 왼쪽 C1–C7 줄에서 슬롯을 고르고, 오른쪽에서 레시피를 바꾸며 FILM·WB·TONE 값을 본다.
/// 시안: `LoadoutScreen`.
class LoadoutEditorPage extends StatefulWidget {
  const LoadoutEditorPage({
    super.key,
    required this.library,
    required this.loadout,
    required this.isNew,
  });

  final LibraryStore library;
  final Loadout loadout;
  final bool isNew;

  static Key slotKey(int slot) => ValueKey('loadout-slot-$slot');
  static const menuKey = ValueKey('loadout-recipe-menu');
  static const nameKey = ValueKey('loadout-name');

  /// 슬롯 줄과 고른 슬롯을 나란히 두는 폭.
  static const sideBySideWidth = 840.0;

  @override
  State<LoadoutEditorPage> createState() => _LoadoutEditorPageState();
}

class _LoadoutEditorPageState extends State<LoadoutEditorPage> {
  late final _name = TextEditingController(text: widget.loadout.name);
  late final _slots = [
    for (final id in widget.loadout.slots) widget.library.recipeById(id)?.id,
  ];

  /// 고른 슬롯(1부터). 처음에는 레시피가 든 첫 슬롯, 없으면 C1.
  late var _selected = _slots.indexWhere((id) => id != null) + 1;

  @override
  void initState() {
    super.initState();
    if (_selected == 0) _selected = 1;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final saved = await widget.library.saveLoadout(
      widget.loadout.copyWith(
        name: name.isEmpty ? widget.loadout.name : name,
        slots: _slots,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    if (!mounted) return;
    final navigator = Navigator.of(context)..pop();
    final recipes = widget.library.slotRecipes(saved);
    // 편집 화면은 닫히므로 목록 위에 띄운다.
    showSavePopup(
      navigator.overlay!.context,
      big: saved.name,
      sans: true,
      slots: [
        for (var i = 0; i < recipes.length; i++)
          if (recipes[i] != null) i + 1,
      ],
      names: [for (final r in recipes) ?r?.name],
      done: '세트 저장',
    );
  }

  Future<void> _delete() async {
    await widget.library.deleteLoadout(widget.loadout.id);
    if (mounted) Navigator.of(context).pop();
  }

  Recipe? _recipeAt(int slot) => widget.library.recipeById(_slots[slot - 1]);

  static const _edge = EdgeInsets.fromLTRB(
    AppSpacing.lg,
    0,
    AppSpacing.lg,
    AppSpacing.lg,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isNew ? '새 세트' : '세트 편집'),
        actions: [
          if (!widget.isNew)
            IconButton(
              tooltip: '삭제',
              onPressed: _delete,
              icon: const Icon(AppIcons.trash),
            ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                Expanded(
                  child: TextField(
                    key: LoadoutEditorPage.nameKey,
                    controller: _name,
                    decoration: const InputDecoration(labelText: '이름'),
                  ),
                ),
                FilledButton(
                  onPressed: _save,
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  child: const Text('세트 저장'),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < LoadoutEditorPage.sideBySideWidth) {
                  return ListView(
                    padding: _edge,
                    children: [
                      _slotColumn(),
                      const SizedBox(height: AppSpacing.lg),
                      _detail(wide: false),
                    ],
                  );
                }
                return Padding(
                  padding: _edge,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.lg,
                    children: [
                      SizedBox(
                        width: 300,
                        child: SingleChildScrollView(child: _slotColumn()),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          child: _detail(wide: true),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _slotColumn() {
    return SlotColumn(
      selected: _selected,
      onSelect: (slot) => setState(() => _selected = slot),
      slots: [
        for (var slot = 1; slot <= _slots.length; slot++)
          (
            filled: _slots[slot - 1] != null,
            child: KeyedSubtree(
              key: LoadoutEditorPage.slotKey(slot),
              child: _SlotName(recipe: _recipeAt(slot)),
            ),
          ),
      ],
    );
  }

  /// 고른 슬롯: 번호와 레시피 메뉴, 레시피의 FILM·WHITE BALANCE·TONE 값.
  Widget _detail({required bool wide}) {
    final recipe = _recipeAt(_selected);
    final groups = recipe == null
        ? const <Widget>[]
        : [
            for (final (title, ids) in slotSections)
              _ValueGroup(title: title, ids: ids, values: recipe.values),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        Row(
          spacing: AppSpacing.md,
          children: [
            Text(
              'C$_selected',
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 30,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
            Expanded(child: _menu(recipe)),
          ],
        ),
        if (groups.isNotEmpty)
          if (wide)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [for (final g in groups) Expanded(child: g)],
              ),
            )
          else
            Column(spacing: AppSpacing.md, children: groups),
      ],
    );
  }

  /// 다른 슬롯에 이미 든 레시피는 그 슬롯 번호를 옆에 보인다. 맨 위는 비움.
  Widget _menu(Recipe? current) {
    String usedIn(String id) => [
      for (var i = 0; i < _slots.length; i++)
        if (_slots[i] == id && i != _selected - 1) 'C${i + 1}',
    ].join(', ');
    return PopupMenuButton<String>(
      key: LoadoutEditorPage.menuKey,
      tooltip: '레시피 고르기',
      position: PopupMenuPosition.under,
      onSelected: (id) =>
          setState(() => _slots[_selected - 1] = id.isEmpty ? null : id),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: '',
          child: _MenuLine(name: '비움', detail: '', on: current == null),
        ),
        for (final recipe in widget.library.recipes)
          PopupMenuItem(
            value: recipe.id,
            child: _MenuLine(
              name: recipe.name,
              detail: [
                usedIn(recipe.id),
                filmOf(recipe.values),
              ].where((s) => s.isNotEmpty).join('   '),
              on: recipe.id == current?.id,
            ),
          ),
      ],
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: Text(
                current?.name ?? '비움',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: current == null ? AppColors.textDim : AppColors.text,
                ),
              ),
            ),
            if (current != null)
              Flexible(
                child: Text(
                  filmOf(current.values),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            const Icon(AppIcons.caretDown, size: 16),
          ],
        ),
      ),
    );
  }
}

/// 슬롯 줄 칸 안의 레시피 이름과 필름. 비었으면 비움.
class _SlotName extends StatelessWidget {
  const _SlotName({required this.recipe});

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final recipe = this.recipe;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          recipe?.name ?? '비움',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: recipe == null ? FontWeight.w500 : FontWeight.w600,
            color: recipe == null ? AppColors.textDim : AppColors.text,
          ),
        ),
        if (recipe != null)
          Text(
            filmOf(recipe.values),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
      ],
    );
  }
}

/// 레시피 메뉴의 한 줄. 지금 고른 것은 빨간빛 바탕과 왼쪽 빨간 막대.
class _MenuLine extends StatelessWidget {
  const _MenuLine({required this.name, required this.detail, required this.on});

  final String name;
  final String detail;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: on,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: on ? AppColors.selectedTint : null,
          border: Border(
            left: BorderSide(
              color: on ? AppColors.accent : Colors.transparent,
              width: 4,
            ),
          ),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            Expanded(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (detail.isNotEmpty)
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// FILM·WHITE BALANCE·TONE 중 한 묶음의 값(읽기 전용). 레시피가 정하지 않은 값은 —.
class _ValueGroup extends StatelessWidget {
  const _ValueGroup({
    required this.title,
    required this.ids,
    required this.values,
  });

  final String title;
  final List<String> ids;
  final Map<String, double> values;

  /// 시안의 줄 이름. 나머지는 필드의 영문 이름을 대문자로.
  static const _labels = {'whiteBalance': 'MODE'};

  String _shown(String id) => switch ((fieldById[id], values[id])) {
    (final field?, final v?) => field.display(v),
    _ => '—',
  };

  @override
  Widget build(BuildContext context) {
    final fields = [
      for (final id in ids)
        if (fieldById[id] case final field?
            when values.containsKey(id) || isApplicable(field, values))
          field,
    ];
    final shiftIds = {'wbShiftRed', 'wbShiftBlue'};
    final hasShift = fields.any((f) => shiftIds.contains(f.id));
    return PlateCard(
      title: title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final field in fields)
            if (!shiftIds.contains(field.id))
              PlateValueRow(
                label: _labels[field.id] ?? field.englishLabel.toUpperCase(),
                value: _shown(field.id),
              ),
          // WB 시프트는 R·B 를 한 줄로.
          if (hasShift)
            PlateValueRow(
              label: 'WB SHIFT',
              value: 'R ${_shown('wbShiftRed')}  B ${_shown('wbShiftBlue')}',
            ),
        ],
      ),
    );
  }
}
