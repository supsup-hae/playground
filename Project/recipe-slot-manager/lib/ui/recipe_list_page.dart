import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/import_menu.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/recipe_photo_strip.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// Recipe hub: each library recipe with the photos shot with it, plus photos
/// shot with settings not in the library. Recipes on the camera (last read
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

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  LibraryStore get library => widget.library;
  PhotosSetup get photos => widget.photos;

  void _edit(BuildContext context, Recipe recipe, {required bool isNew}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            RecipeEditorPage(library: library, recipe: recipe, isNew: isNew),
      ),
    );
  }

  void _saveUnnamed(BuildContext context, UnnamedSetting setting) {
    final film = setting.values['filmSimulation'];
    final imported = importedRecipe(
      name: film == null ? '' : filmName(film.toInt()),
      values: setting.values,
      source: ImportSource.exif,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RecipeEditorPage(
          library: library,
          recipe: imported.recipe,
          isNew: true,
          note: imported.note,
        ),
      ),
    );
  }

  void _openPhoto(BuildContext context, IndexedPhoto photo) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PhotoDetailPage(
          entry: (
            photo: photo,
            place: photos.places.placeOf(photo.info?.location),
          ),
          setup: photos,
          library: library,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        library,
        widget.session,
        photos.store,
        photos.places,
      ]),
      builder: (context, _) {
        final recipes = library.recipes;
        final hub = recipeHub(photos.store.photos, recipes);
        final groups = _groups(hub.recipes);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              // 폭이 모자라면(큰 글꼴) 버튼이 다음 줄로 내려간다.
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: AppSpacing.sm,
                children: [
                  Text('레시피 ${recipes.length}개', style: AppType.label),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      ImportMenu(
                        library: library,
                        session: widget.session,
                        tools: widget.importTools,
                      ),
                      FilledButton.icon(
                        onPressed: () => _edit(
                          context,
                          Recipe(
                            id: newRecipeId(),
                            name: '새 레시피',
                            values: const {},
                            updatedAt: DateTime.now().toUtc(),
                          ),
                          isNew: true,
                        ),
                        icon: const Icon(AppIcons.plus),
                        label: const Text('새 레시피'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: recipes.isEmpty && hub.unnamed.isEmpty
                  ? const EmptyState('레시피 없음')
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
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
                            for (final (:usage, :slot) in group.items)
                              _recipeCard(context, usage, slot: slot),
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
                            _unnamedCard(context, setting),
                        ],
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _recipeCard(
    BuildContext context,
    RecipeUsage usage, {
    required int? slot,
  }) {
    final (:recipe, photos: shot) = usage;
    final meta = _meta(recipe);
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(recipe.name),
            subtitle: meta.isEmpty ? null : Text(meta),
            trailing: slot == null
                ? null
                : Text(
                    'C$slot',
                    style: AppType.label.copyWith(
                      fontFamily: AppType.dialFamily,
                      color: AppColors.accent,
                    ),
                  ),
            onTap: () => _edit(context, recipe, isNew: false),
          ),
          if (shot.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Text(
                '아직 이 레시피로 찍은 사진이 없습니다',
                style: TextStyle(color: AppColors.textMuted),
              ),
            )
          else
            ..._photoRows(
              context,
              shot,
              info: ['사진 ${shot.length}장', ?_frequentCity(shot)].join(' · '),
              action: TextButton(
                onPressed: () => widget.onShowPhotos(recipe.id),
                child: const Text('사진 보기'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _unnamedCard(BuildContext context, UnnamedSetting setting) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          title: Text(switch (setting.values['filmSimulation']) {
            final code? => filmName(code.toInt()),
            null => '필름 시뮬레이션 모름',
          }),
          subtitle: Text(_valuesSummary(setting.values)),
        ),
        ..._photoRows(
          context,
          setting.photos,
          info: [
            '사진 ${setting.photos.length}장',
            ?_frequentCity(setting.photos),
          ].join(' · '),
          action: TextButton.icon(
            onPressed: () => _saveUnnamed(context, setting),
            icon: const Icon(AppIcons.bookmarkSimple),
            label: const Text('레시피로 저장'),
          ),
        ),
      ],
    ),
  );

  /// 사진 수·도시 줄과 버튼, 그 아래 사진 줄.
  List<Widget> _photoRows(
    BuildContext context,
    List<IndexedPhoto> shot, {
    required String info,
    required Widget action,
  }) => [
    Padding(
      padding: const EdgeInsets.only(left: AppSpacing.lg, right: AppSpacing.sm),
      child: Row(
        children: [
          Expanded(
            child: Text(
              info,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
          action,
        ],
      ),
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: RecipePhotoStrip(
        photos: shot,
        thumbnails: photos.thumbnails,
        onOpen: (photo) => _openPhoto(context, photo),
      ),
    ),
  ];

  /// 사진을 가장 많이 찍은 도시(없으면 광역)와 나라. 장소 이름을 아는 사진이 없으면 null.
  String? _frequentCity(List<IndexedPhoto> shot) {
    final counts = <String, int>{};
    for (final photo in shot) {
      final city = photos.places.placeOf(photo.info?.location)?.cityLabel;
      if (city != null && city.isNotEmpty) {
        counts[city] = (counts[city] ?? 0) + 1;
      }
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => b.value > a.value ? b : a).key;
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
                  FilterChip(
                    label: Text('#$tag'),
                    selected: _tags.contains(tag),
                    onSelected: (on) => setState(
                      () => _tags = on
                          ? {..._tags, tag}
                          : ({..._tags}..remove(tag)),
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
      final film => film.split(' + ').first.toUpperCase(),
    };
    final films = {
      for (final (_, name)
          in (fieldById['filmSimulation']! as ChoiceField).choices)
        name.split(' + ').first.toUpperCase(),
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
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.plateHighlight, AppColors.plateShade],
              ),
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
