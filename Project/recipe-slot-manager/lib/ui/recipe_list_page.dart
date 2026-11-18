import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/camera/raw_developer.dart';
import 'package:recipe_slot_manager/ui/import_page.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/discard_guard.dart';
import 'package:recipe_slot_manager/ui/import_menu.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/recipe_photo_strip.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// Recipes (Figma 28:2, 98:56719): the library, plus settings found only in
/// photos. Wide windows edit the picked recipe beside the list; narrow ones
/// open the editor as a page. Recipes on the camera (last read
/// C1–C7) sit in an open CAMERA group; the rest are grouped by film
/// simulation in camera menu order. Search and tag chips narrow the list.
class RecipeListPage extends StatefulWidget {
  const RecipeListPage({
    super.key,
    required this.library,
    required this.session,
    required this.photos,
    required this.onShowPhotos,
    this.importTools = const ImportTools(),
    this.developer,
  });

  /// For the editor's PREVIEW plate.
  final RawDeveloper? developer;

  final LibraryStore library;
  final CameraSession session;
  final PhotosSetup photos;

  /// 레시피 id 를 받아 그 레시피로 찍은 사진을 사진 탭에서 보인다.
  final ValueChanged<String> onShowPhotos;
  final ImportTools importTools;

  @override
  State<RecipeListPage> createState() => _RecipeListPageState();
}

class _RecipeListPageState extends State<RecipeListPage> {
  static const _camera = 'CAMERA';
  static const _noFilm = '필름 지정 안 함';

  // Owned here: the field lives in the list and is rebuilt when scrolled back.
  final _query = TextEditingController();
  var _tags = <String>{};

  /// Groups the user opened. CAMERA starts open, as in the design.
  var _open = {_camera};

  /// List and editor side by side from this width (Figma 28:2).
  static const _sideBySide = 840.0;

  /// Narrow: the recipe opened in place to look at (values, photos, 수정).
  String? _peekedId;

  /// Side by side: the recipe being edited, or a new one not saved yet.
  String? _selectedId;
  ({Recipe recipe, String? note})? _draft;

  /// Whether the editor beside the list has edits not saved yet.
  final _dirty = ValueNotifier(false);

  /// The editor's key and the recipe it was made for. Kept while the editor
  /// has edits, so a version synced in does not start it afresh.
  ({String id, String key})? _editorKey;

  @override
  void dispose() {
    _query.dispose();
    _dirty.dispose();
    super.dispose();
  }

  LibraryStore get library => widget.library;
  PhotosSetup get photos => widget.photos;

  /// Asks before edits beside the list would be thrown away.
  Future<bool> _mayLeave(BuildContext context) async =>
      !_dirty.value || await confirmDiscard(context);

  /// Side by side the editor opens beside the list; otherwise as a page.
  Future<void> _edit(
    BuildContext context,
    Recipe recipe, {
    required bool isNew,
    required bool wide,
    String? note,
    List<IndexedPhoto>? shot,
  }) async {
    if (wide) {
      if (!await _mayLeave(context)) return;
      _dirty.value = false;
      setState(() {
        _draft = isNew ? (recipe: recipe, note: note) : null;
        _selectedId = isNew ? _selectedId : recipe.id;
      });
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeEditorPage(
          library: library,
          recipe: recipe,
          isNew: isNew,
          note: note,
          photos: photos,
          shot: shot,
          onShowPhotos: widget.onShowPhotos,
          session: widget.session,
          developer: widget.developer,
        ),
      ),
    );
  }

  Future<void> _newRecipe(BuildContext context, {required bool wide}) => _edit(
    context,
    Recipe(
      id: newRecipeId(),
      name: '새 레시피',
      values: const {},
      updatedAt: DateTime.now().toUtc(),
    ),
    isNew: true,
    wide: wide,
  );

  Future<void> _saveUnnamed(
    BuildContext context,
    UnnamedSetting setting, {
    required bool wide,
  }) {
    final film = setting.values['filmSimulation'];
    final imported = importedRecipe(
      name: film == null ? '' : filmName(film.toInt()),
      values: setting.values,
      source: ImportSource.exif,
    );
    return _edit(
      context,
      imported.recipe,
      isNew: true,
      wide: wide,
      note: imported.note,
    );
  }

  @override
  Widget build(BuildContext context) {
    // An image dropped anywhere on the screen opens the import already
    // reading it. A screen kept alive behind another tab takes no drops.
    return DropTarget(
      enable: TickerMode.valuesOf(context).enabled,
      onDragDone: (details) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ImportPage(
            library: library,
            session: widget.session,
            tools: widget.importTools,
            dropped: details,
          ),
        ),
      ),
      child: _screen(context),
    );
  }

  Widget _screen(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        library,
        widget.session,
        photos.store,
        photos.places,
      ]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          // Phones held sideways are wide but short: they keep the page.
          final wide =
              constraints.maxWidth >= _sideBySide &&
              !AppBreakpoints.isCompact(context);
          final hub = recipeHub(photos.store.photos, library.recipes);
          final groups = _groups(hub.recipes);
          final shown = wide ? _shown(groups) : null;
          final list = _list(
            context,
            hub,
            groups,
            wide: wide,
            selected: _draft == null ? shown?.id : null,
          );
          if (!wide) return list;
          return TitledScreen(
            title: '레시피',
            trailing: _headActions(context, wide: true),
            child: FramedSplit(side: list, main: _editor(shown, hub)),
          );
        },
      ),
    );
  }

  /// The recipe beside the list: the draft, else the picked one, else the
  /// first listed. The fallback is pinned so that searching, filtering or a
  /// camera read does not swap the recipe being edited.
  Recipe? _shown(List<_Group> groups) {
    if (_draft case final draft?) return draft.recipe;
    final picked = library.recipeById(_selectedId ?? '');
    if (picked != null) return picked;
    final first =
        groups.firstOrNull?.items.firstOrNull?.usage.recipe ??
        library.recipes.firstOrNull;
    _selectedId = first?.id;
    return first;
  }

  Widget _editor(Recipe? recipe, RecipeHub hub) {
    if (recipe == null) return const SizedBox.shrink();
    final draft = _draft;
    final isNew = draft != null;
    final last = library.versionsOf(recipe.id).lastOrNull?.savedAt;
    // A save adds a version; the new key starts the editor afresh from it.
    // The newest time, not the count: only the last 20 versions are kept.
    final kept = _editorKey;
    final key = kept != null && kept.id == recipe.id && _dirty.value
        ? kept.key
        : isNew
        ? 'new-${recipe.id}'
        : '${recipe.id}-${last?.toIso8601String()}';
    _editorKey = (id: recipe.id, key: key);
    return RecipeEditor(
      key: ValueKey(key),
      library: library,
      recipe: recipe,
      isNew: isNew,
      session: widget.session,
      developer: widget.developer,
      note: draft?.note,
      photos: photos,
      shot: [
        for (final usage in hub.recipes)
          if (usage.recipe.id == recipe.id) ...usage.photos,
      ],
      dirty: _dirty,
      onShowPhotos: widget.onShowPhotos,
      onSaved: (saved) => setState(() {
        _draft = null;
        _selectedId = saved.id;
      }),
    );
  }

  /// Search, tags, the grouped recipes and settings found only in photos,
  /// then "새 레시피" and import (Figma 28:2 left, 98:56719).
  /// Import and new recipe, at the right of the title.
  List<Widget> _headActions(BuildContext context, {required bool wide}) => [
    ImportMenu(
      library: library,
      session: widget.session,
      tools: widget.importTools,
    ),
    AppIconButton(
      look: IconButtonLook.outline,
      label: '새 레시피',
      onPressed: () => _newRecipe(context, wide: wide),
      icon: const MotionIcon(AppIcons.plus),
    ),
  ];

  Widget _list(
    BuildContext context,
    RecipeHub hub,
    List<_Group> groups, {
    required bool wide,
    required String? selected,
  }) {
    final recipes = library.recipes;
    final empty = recipes.isEmpty && hub.unnamed.isEmpty;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        // Screen-wide actions sit at the right of the title, not at the end
        // of the list (button-layout.plan.md). Wide windows put them on the
        // screen title instead, so they never hang alone inside the list.
        if (!wide)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                const Expanded(child: Text('레시피', style: AppType.screenTitle)),
                ..._headActions(context, wide: false),
              ],
            ),
          ),
        if (recipes.isNotEmpty) _finder(recipes),
        if (empty)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.md),
            child: EmptyState('레시피 없음'),
          ),
        if (groups.isEmpty && recipes.isNotEmpty)
          const Padding(
            padding: EdgeInsets.all(AppSpacing.lg),
            child: Text(
              '맞는 레시피가 없습니다',
              style: TextStyle(color: AppColors.textMuted),
            ),
          ),
        for (final group in groups) ...[
          _GroupHead(
            title: group.title,
            count: group.items.length,
            open: group.open,
            onTap: group.locked
                ? null
                : () => setState(
                    () => _open = _open.contains(group.title)
                        ? ({..._open}..remove(group.title))
                        : {..._open, group.title},
                  ),
          ),
          if (group.open)
            for (final (index, (:usage, :slot)) in group.items.indexed)
              Reveal(
                key: ValueKey('reveal-${usage.recipe.id}'),
                index: index,
                child: _recipe(context, usage, slot, wide, selected),
              ),
        ],
        if (hub.unnamed.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(0, AppSpacing.xl, 0, AppSpacing.sm),
            child: Text('이름 없는 설정', style: AppType.label),
          ),
          for (final setting in hub.unnamed)
            _RecipeRow(
              name: switch (setting.values['filmSimulation']) {
                final code? => filmName(code.toInt()),
                null => '필름 모름',
              },
              meta: [
                '사진 ${setting.photos.length}장',
                _valuesSummary(setting.values),
              ].where((t) => t.isNotEmpty).join(' · '),
              slot: null,
              selected: false,
              thumbnail: _thumbnail(setting.photos),
              trailing: AppIconButton(
                label: '레시피로 저장',
                onPressed: () => _saveUnnamed(context, setting, wide: wide),
                icon: const MotionIcon(AppIcons.bookmarkSimple),
              ),
              onTap: () => _saveUnnamed(context, setting, wide: wide),
            ),
        ],
        const SizedBox(height: AppSpacing.lg),
      ],
    );
  }

  /// One recipe's row. Beside the editor a tap edits it; on a narrow screen
  /// a tap opens it in place (values at a glance, its photos, 수정) and
  /// another closes it.
  Widget _recipe(
    BuildContext context,
    RecipeUsage usage,
    int? slot,
    bool wide,
    String? selected,
  ) {
    final recipe = usage.recipe;
    void edit() =>
        _edit(context, recipe, isNew: false, wide: wide, shot: usage.photos);
    final peeked = !wide && recipe.id == _peekedId;
    final row = _RecipeRow(
      name: recipe.name,
      meta: _meta(recipe),
      slot: slot,
      selected: wide ? recipe.id == selected : peeked,
      open: wide ? null : peeked,
      thumbnail: _thumbnail(usage.photos),
      onTap: wide
          ? edit
          : () => setState(() => _peekedId = peeked ? null : recipe.id),
    );
    if (wide) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.ease,
          alignment: Alignment.topCenter,
          child: peeked
              ? RecipePeek(
                  recipe: recipe,
                  photos: usage.photos,
                  thumbnails: photos.thumbnails,
                  onEdit: edit,
                  onShowPhotos: () => widget.onShowPhotos(recipe.id),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }

  /// The newest photo shot with it, drawn small; a blank tile without one.
  Widget _thumbnail(List<IndexedPhoto> shot) {
    final photo = shot.firstOrNull;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox(
        width: 40,
        height: 28,
        child: photo == null
            ? const ColoredBox(color: AppColors.surfaceRaised)
            : PhotoThumbnail(photo: photo, thumbnails: photos.thumbnails),
      ),
    );
  }

  /// 'v{versions}   #tag #tag'. Versions are left out when there are none.
  String _meta(Recipe recipe) {
    final versions = library.versionsOf(recipe.id).length;
    return [
      if (versions > 0) 'v$versions',
      if (recipe.tags.isNotEmpty) recipe.tags.map((t) => '#$t').join(' '),
    ].join('   ');
  }

  /// Search box and tag chips (most used first).
  Widget _finder(List<Recipe> recipes) {
    final counts = <String, int>{};
    for (final tag in recipes.expand((r) => r.tags)) {
      counts[tag] = (counts[tag] ?? 0) + 1;
    }
    int byCount(String a, String b) {
      final c = counts[b]!.compareTo(counts[a]!);
      return c != 0 ? c : a.compareTo(b);
    }

    final tags = counts.keys.toList()..sort(byCount);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            decoration: const InputDecoration(
              isDense: true,
              hintText: '이름, 필름, 태그',
              prefixIcon: Icon(AppIcons.magnifyingGlass, size: 16),
            ),
            controller: _query,
            onChanged: (_) => setState(() {}),
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final tag in tags)
                  _TagToggle(
                    tag: tag,
                    on: _tags.contains(tag),
                    onTap: () => setState(
                      () => _tags = _tags.contains(tag)
                          ? ({..._tags}..remove(tag))
                          : {..._tags, tag},
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Recipes that pass the search and tag filter, grouped: CAMERA first
  /// (by slot), then film groups in camera menu order, then no film.
  /// Empty groups are left out. Every group is open while filtering.
  List<_Group> _groups(List<RecipeUsage> usages) {
    final query = _query.text.trim().toLowerCase();
    // A picked tag whose last recipe was deleted has no chip; ignore it.
    final known = {for (final u in usages) ...u.recipe.tags};
    final picked = _tags.where(known.contains).toList();
    final filtering = query.isNotEmpty || picked.isNotEmpty;
    bool matches(Recipe r) =>
        (query.isEmpty ||
            '${r.name} ${filmOf(r.values)} ${r.tags.join(' ')}'
                .toLowerCase()
                .contains(query)) &&
        picked.every(r.tags.contains);
    final camera = widget.session.lastSlots ?? const <SlotSnapshot>[];
    final items = [
      for (final usage in usages)
        if (matches(usage.recipe))
          (
            usage: usage,
            slot: camera
                .where((s) => recipeInSlot(usage.recipe, s))
                .map((s) => s.slot)
                .firstOrNull,
          ),
    ];
    String filmGroup(Recipe r) => switch (filmOf(r.values)) {
      '' => _noFilm,
      final film => _filmGroupOf(film),
    };
    final films = {
      for (final (_, name)
          in (fieldById['filmSimulation']! as ChoiceField).choices)
        _filmGroupOf(name),
      // Film codes the menu does not know still get a group.
      for (final item in items)
        if (filmGroup(item.usage.recipe) case final film when film != _noFilm)
          film,
      _noFilm,
    };
    _Group group(String title, List<_Item> list) => (
      title: title,
      items: list,
      open: filtering || _open.contains(title),
      locked: filtering,
    );
    return [
      group(
        _camera,
        [
          for (final item in items)
            if (item.slot != null) item,
        ]..sort((a, b) => a.slot!.compareTo(b.slot!)),
      ),
      for (final film in films)
        group(film, [
          for (final item in items)
            if (item.slot == null && filmGroup(item.usage.recipe) == film) item,
        ]),
    ].where((g) => g.items.isNotEmpty).toList();
  }

  /// 필름 시뮬레이션 밖의 값을 필드 표 순서로 4개까지.
  String _valuesSummary(Map<String, double> values) => [
    for (final field in recipeFields)
      if (field.id != 'filmSimulation' && values[field.id] != null)
        '${field.label} ${field.display(values[field.id]!)}',
  ].take(4).join(' · ');
}

/// A film's group: the name before a filter or alias (`ACROS+R FILTER` and
/// `ACROS` are both ACROS, `PROVIA/STANDARD` is PROVIA).
String _filmGroupOf(String film) =>
    film.split(RegExp('[/+]')).first.trim().toUpperCase();

typedef _Item = ({RecipeUsage usage, int? slot});

/// [locked]: forced open while filtering, so the head does not toggle.
typedef _Group = ({String title, List<_Item> items, bool open, bool locked});

/// Silver plate head of a recipe group. Tap to open or close it.
class _GroupHead extends StatelessWidget {
  const _GroupHead({
    required this.title,
    required this.count,
    required this.open,
    required this.onTap,
  });

  final String title;
  final int count;
  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.xs),
      child: Semantics(
        button: onTap != null,
        expanded: onTap == null ? null : open,
        child: Material(
          type: MaterialType.transparency,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              gradient: AppDecor.plate,
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: onTap,
              child: Container(
                height: AppBreakpoints.tapHeight(context, 28),
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: PlateCard.titleStyle,
                      ),
                    ),
                    Text(
                      '$count',
                      style: PlateCard.titleStyle.copyWith(
                        color: AppColors.plateMuted,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    AnimatedRotation(
                      turns: open ? 0 : -0.25,
                      duration: AppMotion.of(context, AppMotion.fade),
                      curve: AppMotion.ease,
                      child: const Icon(
                        AppIcons.caretDown,
                        size: 14,
                        color: AppColors.plateText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One recipe in the list: the newest photo shot with it, name, versions and
/// tags, and the camera slot it is in. The picked one has a red bar.
class _RecipeRow extends StatelessWidget {
  const _RecipeRow({
    required this.name,
    required this.meta,
    required this.slot,
    required this.selected,
    required this.thumbnail,
    required this.onTap,
    this.trailing,
    this.open,
  });

  /// Whether the row is opened in place; null when it does not open.
  final bool? open;

  final String name;
  final String meta;
  final int? slot;
  final bool selected;
  final Widget thumbnail;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: PressScale(
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fade),
            curve: AppMotion.ease,
            constraints: BoxConstraints(
              minHeight: AppBreakpoints.tapHeight(context, 56),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected ? AppColors.selectedTint : null,
              border: Border(
                left: BorderSide(
                  color: selected ? AppColors.accent : Colors.transparent,
                  width: 4,
                ),
              ),
            ),
            child: Row(
              spacing: AppSpacing.md,
              children: [
                thumbnail,
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (meta.isNotEmpty)
                        Text(
                          meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (slot case final slot?)
                  Text(
                    'C$slot',
                    style: const TextStyle(
                      fontFamily: AppType.dialFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppColors.accent,
                    ),
                  ),
                ?trailing,
                if (open case final open?)
                  AnimatedRotation(
                    turns: open ? 0.5 : 0,
                    duration: AppMotion.of(context, AppMotion.move),
                    curve: AppMotion.ease,
                    child: const Icon(
                      AppIcons.caretDown,
                      size: 16,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A recipe opened in place under its row: the photos shot with it, every
/// set value as a chip, and the way into the editor.
class RecipePeek extends StatelessWidget {
  const RecipePeek({
    super.key,
    required this.recipe,
    required this.photos,
    required this.thumbnails,
    required this.onEdit,
    required this.onShowPhotos,
  });

  final Recipe recipe;
  final List<IndexedPhoto> photos;
  final PhotoThumbnails thumbnails;
  final VoidCallback onEdit;
  final VoidCallback onShowPhotos;

  @override
  Widget build(BuildContext context) {
    final values = recipe.values;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          left: BorderSide(color: AppColors.accent, width: 4),
          bottom: BorderSide(color: AppColors.divider),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          if (photos.isEmpty)
            const Text(
              '찍은 사진 없음',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted),
            )
          else
            RecipePhotoStrip(
              photos: photos,
              thumbnails: thumbnails,
              onOpen: (_) => onShowPhotos(),
            ),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              for (final field in recipeFields)
                if (values[field.id] case final value?
                    when isApplicable(field, values))
                  _ValueChip(
                    label: field.englishLabel.toUpperCase(),
                    value: field.display(value),
                  ),
            ],
          ),
          // The peeked recipe's own actions, at its end edge.
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: AppSpacing.xs,
            children: [
              if (photos.isNotEmpty)
                TextButton.icon(
                  onPressed: onShowPhotos,
                  icon: const MotionIcon(AppIcons.images, size: 18),
                  label: Text(
                    '${photos.length}',
                    semanticsLabel: '사진 ${photos.length}장',
                  ),
                ),
              AppIconButton(
                look: IconButtonLook.outline,
                label: '수정',
                onPressed: onEdit,
                icon: const MotionIcon(AppIcons.pencilSimple),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One set value: its engraved name, then the value.
class _ValueChip extends StatelessWidget {
  const _ValueChip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.line),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: const TextStyle(
                fontSize: 12,
                letterSpacing: 0.4,
                color: AppColors.textMuted,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
        style: const TextStyle(
          fontFamily: AppType.dialFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }
}

/// A tag filter: plain muted text that becomes a red chip when on.
class _TagToggle extends StatelessWidget {
  const _TagToggle({required this.tag, required this.on, required this.onTap});

  final String tag;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fade),
          curve: AppMotion.ease,
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 30),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          decoration: BoxDecoration(
            color: on ? AppColors.chip : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          // A shrink-wrapped row centres the text without stretching wide.
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '#$tag',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: on ? AppColors.onChip : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
