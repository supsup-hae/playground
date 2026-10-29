import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';

/// 세트 하나를 편집한다: 이름과, 슬롯 1–7 마다 넣을 레시피(비우면 그대로).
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

  @override
  State<LoadoutEditorPage> createState() => _LoadoutEditorPageState();
}

class _LoadoutEditorPageState extends State<LoadoutEditorPage> {
  late var _name = widget.loadout.name;
  late final _slots = [
    for (final id in widget.loadout.slots) widget.library.recipeById(id)?.id,
  ];

  /// 마지막으로 고른 슬롯(1부터). 세로 슬롯 줄에 빨간 점으로 보인다.
  int? _selected;

  Future<void> _save() async {
    final name = _name.trim();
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

  @override
  Widget build(BuildContext context) {
    final recipes = widget.library.recipes;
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: FilledButton(onPressed: _save, child: const Text('저장')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        children: [
          TextFormField(
            initialValue: _name,
            decoration: const InputDecoration(labelText: '이름'),
            onChanged: (v) => _name = v,
          ),
          const SizedBox(height: AppSpacing.xl),
          SlotColumn(
            selected: _selected,
            onSelect: (slot) => setState(() => _selected = slot),
            slots: [
              for (var i = 0; i < _slots.length; i++)
                (
                  filled: _slots[i] != null,
                  child: DropdownButton<String?>(
                    key: ValueKey('slot-${i + 1}'),
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    value: _slots[i],
                    onTap: () => setState(() => _selected = i + 1),
                    onChanged: (id) => setState(() {
                      _slots[i] = id;
                      _selected = i + 1;
                    }),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('변경 없음 (비움)'),
                      ),
                      for (final recipe in recipes)
                        DropdownMenuItem(
                          value: recipe.id,
                          child: Text(recipe.name),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
