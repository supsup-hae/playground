import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/ui/delete_with_undo.dart';
import 'package:recipe_slot_manager/ui/discard_guard.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/recipe_photos_plate.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:recipe_slot_manager/ui/value_groups.dart';
import 'package:recipe_slot_manager/design/motion.dart';

/// 세트 하나를 편집한다: 이름과, 슬롯 C1–C7 마다 넣을 레시피(비우면 카메라 그대로).
/// 왼쪽 C1–C7 줄에서 슬롯을 고르고, 오른쪽에서 레시피를 바꾸며 FILM·WB·TONE 값을 본다.
/// 시안: `LoadoutScreen`.
class LoadoutEditorPage extends StatefulWidget {
  const LoadoutEditorPage({
    super.key,
    required this.library,
    required this.loadout,
    required this.isNew,
    this.photos,
  });

  final LibraryStore library;
  final Loadout loadout;
  final bool isNew;

  /// Photos indexed on this device. With it, the picked slot shows the
  /// photos shot with its recipe.
  final PhotosSetup? photos;

  static Key slotKey(int slot) => ValueKey('loadout-slot-$slot');
  static const menuKey = ValueKey('loadout-recipe-menu');
  static const nameKey = ValueKey('loadout-name');

  @override
  State<LoadoutEditorPage> createState() => _LoadoutEditorPageState();
}

class _LoadoutEditorPageState extends State<LoadoutEditorPage> {
  /// PHOTOS: how many photos were shot with [recipe], and a strip of them
  /// that opens a photo's detail.
  /// The PHOTOS plate of the picked slot's recipe.
  Widget _photos(PhotosSetup setup, Recipe recipe) => ListenableBuilder(
    listenable: setup.store,
    builder: (context, _) => RecipePhotosPlate(
      // A slot with another recipe starts at its newest photo.
      key: ValueKey(recipe.id),
      photos:
          recipeHub(
                setup.store.photos,
                widget.library.recipes,
                past: widget.library.pastValuesOf,
              ).recipes
              .where((u) => u.recipe.id == recipe.id)
              .firstOrNull
              ?.photos ??
          const [],
      setup: setup,
      library: widget.library,
    ),
  );

  late final _name = TextEditingController(text: widget.loadout.name);
  late final _slots = [
    for (final id in widget.loadout.slots) widget.library.recipeById(id)?.id,
  ];

  /// 고른 슬롯(1부터). 처음에는 레시피가 든 첫 슬롯, 없으면 C1.
  late var _selected = math.max(1, _slots.indexWhere((id) => id != null) + 1);

  /// 지금 넣을 레시피 id. 편집하는 동안 지워진 레시피는 비운다.
  List<String?> get _liveSlots => [
    for (var slot = 1; slot <= _slots.length; slot++) _recipeAt(slot)?.id,
  ];

  /// Something to save: a new set, or [_changed].
  bool get _dirty => widget.isNew || _changed;

  /// Another name or other recipes than the set opened with.
  bool get _changed {
    final name = _name.text.trim();
    final slots = _liveSlots;
    final saved = widget.loadout.slots;
    return (name.isNotEmpty && name != widget.loadout.name) ||
        slots.length != saved.length ||
        [for (var i = 0; i < slots.length; i++) slots[i] != saved[i]]
            .contains(true);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// A save is running; pressing again does nothing.
  var _saving = false;

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    setState(() => _saving = true);
    final Loadout saved;
    try {
      saved = await widget.library.saveLoadout(
        widget.loadout.copyWith(
          name: name.isEmpty ? widget.loadout.name : name,
          slots: _liveSlots,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    } on FileSystemException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('저장하지 못했습니다: ${e.message}')));
      return;
    }
    if (!mounted) return;
    final navigator = Navigator.of(context)..pop();
    final recipes = widget.library.slotRecipes(saved);
    // Show the popup on the navigator overlay because the editor route just popped.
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

  Future<void> _delete() => deleteWithUndo(
    context,
    name: widget.loadout.name,
    delete: () => widget.library.deleteLoadout(widget.loadout.id),
    restore: () => widget.library.restoreLoadout(widget.loadout.id),
  );

  Recipe? _recipeAt(int slot) => widget.library.recipeById(_slots[slot - 1]);

  /// 값 묶음 셋을 나란히 두는 폭.

  @override
  Widget build(BuildContext context) {
    return ShutterPage(
      body: SafeArea(
        // Typing a name or a recipe deleted elsewhere changes the offer.
        child: ListenableBuilder(
          listenable: Listenable.merge([_name, widget.library]),
          builder: (context, child) => DiscardGuard(
            dirty: _changed,
            child: SaveOfferer(
              offer: _dirty
                  ? SaveOffer(
                      label: '세트 저장',
                      onSave: _saving ? null : _save,
                      busy: _saving,
                      saved: _name.text.trim().isEmpty
                          ? widget.loadout.name
                          : _name.text.trim(),
                    )
                  : null,
              child: child!,
            ),
          ),
          child: _body(),
        ),
      ),
    );
  }

  Widget _body() {
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Back beside the set's name, which is the title (Figma 27:2).
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                spacing: AppSpacing.md,
                children: [
                  if (Navigator.of(context).canPop())
                    const BackTile(label: '세트 목록으로'),
                  Expanded(
                    child: TextField(
                      key: LoadoutEditorPage.nameKey,
                      controller: _name,
                      style: AppType.screenTitle,
                      decoration: const InputDecoration(
                        isDense: true,
                        hintText: '세트 이름',
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (!widget.isNew)
                    AppIconButton(
                      label: '삭제',
                      onPressed: _delete,
                      icon: const MotionIcon(AppIcons.trash),
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: widget.library,
                builder: (context, _) => SlotSplit(
                  slots: _slotColumn(),
                  detail: _detail(),
                  aside: switch ((widget.photos, _recipeAt(_selected))) {
                    (final setup?, final recipe?) => _photos(setup, recipe),
                    _ => null,
                  },
                ),
              ),
            ),
          ],
        ),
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
            filled: _recipeAt(slot) != null,
            child: KeyedSubtree(
              key: LoadoutEditorPage.slotKey(slot),
              child: RecipeNameFilm(
                name: _recipeAt(slot)?.name,
                film: filmOf(_recipeAt(slot)?.values ?? const {}),
              ),
            ),
          ),
      ],
    );
  }

  /// 고른 슬롯: 번호와 레시피 메뉴, 레시피의 FILM·WHITE BALANCE·TONE 값(넓으면 3열).
  Widget _detail() {
    final recipe = _recipeAt(_selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        Row(
          spacing: AppSpacing.md,
          children: [
            SlotNumber(_selected),
            Expanded(child: _menu(recipe)),
          ],
        ),
        if (recipe != null) ValueGroups(values: recipe.values),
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
      popUpAnimationStyle: coverAnimation(context),
      key: LoadoutEditorPage.menuKey,
      tooltip: '레시피 고르기',
      position: PopupMenuPosition.under,
      onSelected: (id) =>
          setState(() => _slots[_selected - 1] = id.isEmpty ? null : id),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: '',
          child: _MenuLine(name: '비워 둠', detail: '', on: current == null),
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
        decoration: AppDecor.well,
        child: Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: Text(
                current?.name ?? '비워 둠',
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
