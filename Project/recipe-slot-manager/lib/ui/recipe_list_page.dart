import 'dart:math' as math;

import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/ui/import_page.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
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
import 'package:recipe_slot_manager/ui/recipe_view_pane.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// Recipes (Figma 28:2, 98:56719): the library, plus settings found only in
/// photos. Wide windows show the picked recipe beside the list and edit it
/// there only after "수정" (V1); narrow ones open it in place and edit it
/// as a page. Recipes on the camera (last read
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
  });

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
  static const _sideBySide = AppBreakpoints.split;

  /// Narrow: the recipe opened in place to look at (values, photos, 수정).
  String? _peekedId;

  /// Side by side: the recipe shown, or a new one not saved yet.
  String? _selectedId;
  ({Recipe recipe, String? note})? _draft;

  /// Side by side: whether the shown recipe is open in the editor ("수정").
  /// A draft is always edited.
  var _editing = false;

  /// The recipe whose row was last brought into view (H1). A recipe shown
  /// any other way than by tapping its row opens its group and scrolls to
  /// it once; closing that group afterwards is left alone.
  String? _revealedId;

  /// Bumped on each such reveal: the row lights up once.
  var _flash = 0;

  final _listScroll = ScrollController();
  final _shownRowKey = GlobalKey();

  /// Whether the editor beside the list has edits not saved yet.
  final _dirty = ValueNotifier(false);

  /// The editor's key and the recipe it was made for. Kept while the editor
  /// has edits, so a version synced in does not start it afresh.
  ({String id, String key})? _editorKey;

  @override
  void dispose() {
    _query.dispose();
    _dirty.dispose();
    _listScroll.dispose();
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
        if (!isNew) {
          _selectedId = recipe.id;
          _editing = true;
        }
      });
      return;
    }
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => RecipeEditorPage(
          library: library,
          recipe: recipe,
          isNew: isNew,
          note: note,
          photos: photos,
          shot: shot,
          onShowPhotos: widget.onShowPhotos,
          session: widget.session,
        ),
      ),
    );
  }

  /// Side by side, a tapped row is shown beside the list, not edited.
  Future<void> _view(BuildContext context, Recipe recipe) async {
    if (!await _mayLeave(context)) return;
    _dirty.value = false;
    setState(() {
      _draft = null;
      _editing = false;
      _selectedId = recipe.id;
      // Its row is in view already: no scroll, no light.
      _revealedId = recipe.id;
    });
  }

  /// Leaves the editor beside the list for the view, asking first when
  /// there are edits. A draft is dropped.
  Future<void> _stopEditing(BuildContext context) async {
    if (!await _mayLeave(context)) return;
    _dirty.value = false;
    setState(() {
      _draft = null;
      _editing = false;
    });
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
        AppPageRoute<void>(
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
          final hub = recipeHub(
            photos.store.photos,
            library.recipes,
            past: library.pastValuesOf,
          );
          var groups = _groups(hub.recipes);
          final shown = wide ? _shown(groups) : null;
          if (shown != null && _draft == null && shown.id != _revealedId) {
            groups = _reveal(shown, groups, hub);
          }
          final editing = wide && (_editing || _draft != null);
          final list = _list(
            context,
            hub,
            groups,
            wide: wide,
            selected: _draft == null ? shown?.id : null,
            editing: editing,
          );
          if (!wide) return list;
          return TitledScreen(
            title: '레시피',
            trailing: _headActions(context, wide: true),
            child: FramedSplit(
              // Dimmed while editing; a tap still works and asks first.
              side: AnimatedOpacity(
                opacity: editing ? 0.45 : 1,
                duration: AppMotion.of(context, AppMotion.fade),
                curve: AppMotion.ease,
                child: list,
              ),
              main: _main(context, shown, hub, editing: editing),
            ),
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

  /// H1: opens the group holding [shown], once per recipe, and scrolls its
  /// row into view after this frame. Returns the groups as now open.
  List<_Group> _reveal(Recipe shown, List<_Group> groups, RecipeHub hub) {
    _revealedId = shown.id;
    _flash++;
    final group = groups
        .where((g) => g.items.any((i) => i.usage.recipe.id == shown.id))
        .firstOrNull;
    if (group == null) return groups;
    if (!group.open) _open = {..._open, group.title};
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToShown(3));
    return group.open ? groups : _groups(hub.recipes);
  }

  /// Scrolls the list so the shown row is in view, unless it already is.
  /// A row far down is not built yet: jump near it and try again.
  void _scrollToShown(int tries) {
    if (!mounted || !_listScroll.hasClients) return;
    final position = _listScroll.position;
    final box = _shownRowKey.currentContext?.findRenderObject();
    if (box is RenderBox && box.attached) {
      final viewport = RenderAbstractViewport.of(box);
      final top = viewport.getOffsetToReveal(box, 0).offset;
      final bottom = viewport.getOffsetToReveal(box, 1).offset;
      if (position.pixels >= bottom && position.pixels <= top) return;
      final to = viewport
          .getOffsetToReveal(box, 0.3)
          .offset
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      final duration = AppMotion.of(context, AppMotion.move);
      if (duration == Duration.zero) {
        position.jumpTo(to);
      } else {
        position.animateTo(to, duration: duration, curve: AppMotion.ease);
      }
      return;
    }
    if (tries == 0) return;
    position.jumpTo(
      math.min(
        position.pixels + position.viewportDimension,
        position.maxScrollExtent,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToShown(tries - 1),
    );
  }

  /// Beside the list: the recipe's view, or the editor after "수정" (and
  /// for a draft) under a bar that leaves it.
  Widget _main(
    BuildContext context,
    Recipe? recipe,
    RecipeHub hub, {
    required bool editing,
  }) {
    if (recipe == null) return const SizedBox.shrink();
    final shot = [
      for (final usage in hub.recipes)
        if (usage.recipe.id == recipe.id) ...usage.photos,
    ];
    final Widget child;
    if (editing) {
      child = Column(
        key: const ValueKey('recipe-editing'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EditBar(onCancel: () => _stopEditing(context)),
          Expanded(child: _editor(recipe, shot)),
        ],
      );
    } else {
      child = RecipeViewPane(
        key: ValueKey('recipe-view-${recipe.id}'),
        library: library,
        recipe: recipe,
        shot: shot,
        setup: photos,
        session: widget.session,
        onShowPhotos: () => widget.onShowPhotos(recipe.id),
        onEdit: () => setState(() => _editing = true),
      );
    }
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fade),
      switchInCurve: AppMotion.ease,
      switchOutCurve: AppMotion.ease,
      child: child,
    );
  }

  Widget _editor(Recipe recipe, List<IndexedPhoto> shot) {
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
      note: draft?.note,
      photos: photos,
      shot: shot,
      dirty: _dirty,
      onShowPhotos: widget.onShowPhotos,
      // Saved: back to looking at it, its row lit in the list.
      onSaved: (saved) => setState(() {
        _draft = null;
        _editing = false;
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
    bool editing = false,
  }) {
    final recipes = library.recipes;
    final empty = recipes.isEmpty && hub.unnamed.isEmpty;
    final list = empty
        ? EmptyArea(
            child: EmptyState(
              '레시피 없음',
              icon: AppIcons.filmStrip,
              action: FilledButton.icon(
                onPressed: () => _newRecipe(context, wide: wide),
                icon: const MotionIcon(AppIcons.plus),
                label: const Text('새 레시피'),
              ),
            ),
          )
        : ListView(
            controller: wide ? _listScroll : null,
            padding: wide
                ? const EdgeInsets.all(AppSpacing.lg)
                : const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    0,
                    AppSpacing.lg,
                    AppSpacing.lg,
                  ),
            children: [
              if (recipes.isNotEmpty) _finder(recipes),
              if (groups.isEmpty && recipes.isNotEmpty)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    '조건에 맞는 레시피 없음',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              if (_draft case final draft? when wide)
                _RecipeRow(
                  key: const ValueKey('recipe-draft-row'),
                  name: draft.recipe.name.isEmpty ? '새 레시피' : draft.recipe.name,
                  meta: '저장 전',
                  slot: null,
                  selected: true,
                  editing: true,
                  thumbnail: _blankThumbnail(plus: true),
                  onTap: () {},
                ),
              for (final group in groups) ...[
                _GroupHead(
                  title: group.title,
                  count: group.items.length,
                  open: group.open,
                  // H1: a closed group holding the shown recipe says so.
                  mark: wide && !group.open && selected != null
                      ? group.items
                            .where((i) => i.usage.recipe.id == selected)
                            .firstOrNull
                            ?.usage
                            .recipe
                            .name
                      : null,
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
                      child: _recipe(
                        context,
                        usage,
                        slot,
                        wide,
                        selected,
                        editing: editing,
                      ),
                    ),
              ],
              if (hub.unnamed.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.fromLTRB(
                    0,
                    AppSpacing.xl,
                    0,
                    AppSpacing.sm,
                  ),
                  child: Text('이름 없는 설정', style: AppType.label),
                ),
                for (final setting in hub.unnamed)
                  _RecipeRow(
                    name: switch (setting.values['filmSimulation']) {
                      final code? => filmName(code.toInt()),
                      null => '필름 알 수 없음',
                    },
                    meta: [
                      '사진 ${setting.photos.length}장',
                      _valuesSummary(setting.values),
                    ].where((t) => t.isNotEmpty).join(' · '),
                    slot: null,
                    selected: false,
                    thumbnail: _thumbnail(
                      setting.photos,
                      filmDefaultColor(setting.values),
                    ),
                    trailing: AppIconButton(
                      label: '레시피로 저장',
                      onPressed: () =>
                          _saveUnnamed(context, setting, wide: wide),
                      icon: const MotionIcon(AppIcons.bookmarkSimple),
                    ),
                    onTap: () => _saveUnnamed(context, setting, wide: wide),
                  ),
              ],
              const SizedBox(height: AppSpacing.lg),
            ],
          );
    if (wide) return list;
    // Phones: the head stands above the list, like the other tabs, so it
    // stays still while the tab turns. Screen-wide actions sit at the right
    // of the title, not at the end of the list (button-layout.plan.md).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHead(
          title: const Text('레시피', style: AppType.screenTitle),
          trailing: _headActions(context, wide: false),
        ),
        Expanded(child: list),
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
    String? selected, {
    bool editing = false,
  }) {
    final recipe = usage.recipe;
    void edit() =>
        _edit(context, recipe, isNew: false, wide: wide, shot: usage.photos);
    final peeked = !wide && recipe.id == _peekedId;
    final shown = wide && recipe.id == selected;
    final row = _RecipeRow(
      key: shown ? _shownRowKey : null,
      flash: shown && recipe.id == _revealedId ? _flash : null,
      editing: shown && editing,
      name: recipe.name,
      meta: _meta(recipe),
      slot: slot,
      selected: wide ? recipe.id == selected : peeked,
      open: wide ? null : peeked,
      thumbnail: _thumbnail(usage.photos, filmColor(recipe)),
      onTap: wide
          ? () => _view(context, recipe)
          : () => setState(() => _peekedId = peeked ? null : recipe.id),
    );
    if (wide) return row;
    // The editor opened from the peek grows out of this row and its peek.
    return OpenFrom(
      child: Column(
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
      ),
    );
  }

  /// The list's empty 40×28 tile; with [plus] for a recipe not saved yet.
  Widget _blankThumbnail({bool plus = false}) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.sm),
    child: SizedBox(
      width: 40,
      height: 28,
      child: ColoredBox(
        color: AppColors.surfaceRaised,
        child: plus
            ? const Icon(AppIcons.plus, size: 16, color: AppColors.text)
            : null,
      ),
    ),
  );

  /// The newest photo shot with it, drawn small; without one, a piece of
  /// film in the recipe's [color] (N5).
  Widget _thumbnail(List<IndexedPhoto> shot, Color? color) {
    final photo = shot.firstOrNull;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: SizedBox(
        width: 40,
        height: 28,
        child: photo == null
            ? CustomPaint(painter: _FilmTile(color ?? AppColors.surfaceRaised))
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
  String _valuesSummary(Map<String, double> values) =>
      valuesSummary(values).join(' · ');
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
    this.mark,
  });

  /// The shown recipe's name when it is inside this closed group (H1).
  final String? mark;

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
                    // Name, then the shown recipe's mark; the count
                    // stays at the right edge.
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            flex: 3,
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PlateCard.titleStyle,
                            ),
                          ),
                          if (mark case final mark?) ...[
                            const SizedBox(width: AppSpacing.sm),
                            Container(
                              key: const ValueKey('group-mark'),
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              flex: 2,
                              child: Text(
                                mark,
                                key: const ValueKey('group-mark-name'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.plateMuted,
                                ),
                              ),
                            ),
                          ],
                        ],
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
    super.key,
    required this.name,
    required this.meta,
    required this.slot,
    required this.selected,
    required this.thumbnail,
    required this.onTap,
    this.trailing,
    this.open,
    this.flash,
    this.editing = false,
  });

  /// Whether the row is opened in place; null when it does not open.
  final bool? open;

  /// Set when the row was just brought into view; a new value lights the
  /// picked row once (H1).
  final int? flash;

  /// The row is open in the editor beside the list: "수정 중".
  final bool editing;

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
          child: _lit(
            context,
            AnimatedContainer(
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
                      style: TextStyle(
                        fontFamily: AppType.dialFamily,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        // Red on the red-tinted selected row is under 4.5:1;
                        // the red bar already marks the selection.
                        color: selected ? AppColors.text : AppColors.accent,
                      ),
                    ),
                  if (editing)
                    const Text(
                      '수정 중',
                      style: TextStyle(
                        fontSize: 12,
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
      ),
    );
  }

  /// A row just brought into view (H1) is lit red and fades to the picked
  /// tint, so the eye finds it.
  Widget _lit(BuildContext context, Widget row) {
    final flash = this.flash;
    if (flash == null || !selected) return row;
    return TweenAnimationBuilder<double>(
      key: ValueKey('flash-$flash'),
      tween: Tween(begin: 1, end: 0),
      duration: AppMotion.of(context, AppMotion.slide),
      curve: AppMotion.ease,
      child: row,
      builder: (context, t, child) => Container(
        foregroundDecoration: BoxDecoration(
          color: AppColors.chip.withValues(alpha: 0.5 * t),
        ),
        child: child,
      ),
    );
  }
}

/// The bar over the editor beside the list: "수정 중" and the way back to
/// the view without saving (saving is the shutter's, as before).
class _EditBar extends StatelessWidget {
  const _EditBar({required this.onCancel});

  final VoidCallback onCancel;

  static const cancelKey = ValueKey('recipe-edit-cancel');

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surfaceRaised,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.chip,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Text(
              '수정 중',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.onChip,
              ),
            ),
          ),
          const Spacer(),
          OutlinedButton(
            key: cancelKey,
            onPressed: onCancel,
            child: const Text('취소'),
          ),
        ],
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
                  ValueChip(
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

/// A tag filter: plain muted text that becomes a red chip when on.
class _TagToggle extends StatelessWidget {
  const _TagToggle({required this.tag, required this.on, required this.onTap});

  final String tag;
  final bool on;
  final VoidCallback onTap;

  static const _chipHeight = 30.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      // The chip shows 30 tall; the tap area is the full control height
      // (44 on phones), as with ChangeChip.
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, _chipHeight),
          ),
          child: Align(
            widthFactor: 1,
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fade),
              curve: AppMotion.ease,
              height: _chipHeight,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              decoration: BoxDecoration(
                color: on ? AppColors.chip : null,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              // A shrink-wrapped row centres the text without stretching.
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
        ),
      ),
    );
  }
}

/// A recipe's colour as a small piece of film: the colour with a row of
/// sprocket holes along the top and the bottom, like the photo strip's.
class _FilmTile extends CustomPainter {
  const _FilmTile(this.color);

  final Color color;

  static const _hole = 3.0, _pitch = 6.0, _edge = 2.0;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final holes = Paint()..color = AppColors.recess.withValues(alpha: 0.55);
    final count = ((size.width - _edge * 2) / _pitch).floor();
    final start = (size.width - (count * _pitch - (_pitch - _hole))) / 2;
    for (var i = 0; i < count; i++) {
      final x = start + i * _pitch;
      for (final y in [_edge, size.height - _edge - _hole]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, _hole, _hole),
            const Radius.circular(0.5),
          ),
          holes,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FilmTile old) => old.color != color;
}
