import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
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

/// 레시피 허브: 보관함의 레시피마다 그 레시피로 찍은 사진, 보관함에 없는 설정으로 찍은 사진.
/// 레시피를 누르면 편집하고, "사진 보기" 는 [onShowPhotos] 로 사진 탭에 넘긴다.
class RecipeListPage extends StatelessWidget {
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
      listenable: Listenable.merge([library, photos.store, photos.places]),
      builder: (context, _) {
        final recipes = library.recipes;
        final hub = recipeHub(photos.store.photos, recipes);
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
                        session: session,
                        tools: importTools,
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
                  ? const Center(child: Text('레시피가 없습니다'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        0,
                        AppSpacing.lg,
                        AppSpacing.lg,
                      ),
                      children: [
                        for (final usage in hub.recipes)
                          _recipeCard(context, usage),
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

  Widget _recipeCard(BuildContext context, RecipeUsage usage) {
    final (:recipe, photos: shot) = usage;
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(recipe.name),
            subtitle: Text(_summary(recipe)),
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
                onPressed: () => onShowPhotos(recipe.id),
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

  String _summary(Recipe recipe) => [
    switch (recipe.values['filmSimulation']) {
      final code? => fieldById['filmSimulation']!.display(code),
      null => '필름 시뮬레이션: 카메라 설정 유지',
    },
    ...recipe.tags.map((t) => '#$t'),
  ].join('  ');

  /// 필름 시뮬레이션 밖의 값을 필드 표 순서로 4개까지.
  String _valuesSummary(Map<String, double> values) => [
    for (final field in recipeFields)
      if (field.id != 'filmSimulation' && values[field.id] != null)
        '${field.label} ${field.display(values[field.id]!)}',
  ].take(4).join(' · ');
}
