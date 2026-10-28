import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/apply_loadout_page.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';

/// 상황별 세트 목록. 편집하거나, 카메라와 비교한 뒤 7슬롯에 쓴다.
class LoadoutListPage extends StatelessWidget {
  const LoadoutListPage({
    super.key,
    required this.library,
    required this.session,
    this.placeLogger,
  });

  final LibraryStore library;
  final CameraSession session;
  final PlaceLogger? placeLogger;

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final loadouts = library.loadouts;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Row(
                children: [
                  Text('세트 ${loadouts.length}개', style: AppType.label),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () => _push(
                      context,
                      LoadoutEditorPage(
                        library: library,
                        loadout: Loadout(
                          id: newRecipeId(),
                          name: '새 세트',
                          slots: List.filled(FujiProp.slotCount, null),
                          updatedAt: DateTime.now().toUtc(),
                        ),
                        isNew: true,
                      ),
                    ),
                    icon: const Icon(AppIcons.plus),
                    label: const Text('새 세트'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: loadouts.isEmpty
                  ? const Center(child: Text('세트가 없습니다'))
                  : ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.lg,
                      ),
                      children: [
                        for (final loadout in loadouts)
                          _LoadoutCard(
                            loadout: loadout,
                            library: library,
                            onEdit: () => _push(
                              context,
                              LoadoutEditorPage(
                                library: library,
                                loadout: loadout,
                                isNew: false,
                              ),
                            ),
                            onApply: () => _push(
                              context,
                              ApplyLoadoutPage(
                                session: session,
                                library: library,
                                loadout: loadout,
                                placeLogger: placeLogger,
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _LoadoutCard extends StatelessWidget {
  const _LoadoutCard({
    required this.loadout,
    required this.library,
    required this.onEdit,
    required this.onApply,
  });

  final Loadout loadout;
  final LibraryStore library;
  final VoidCallback onEdit;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final recipes = library.slotRecipes(loadout);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 실버 상판 머리: 세트 이름과 단추.
          ColoredBox(
            color: AppColors.plate,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      loadout.name,
                      style: const TextStyle(
                        color: AppColors.plateText,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: onEdit,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.plateText,
                    ),
                    child: const Text('편집'),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  FilledButton(
                    onPressed: onApply,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.plateText,
                      foregroundColor: AppColors.plate,
                    ),
                    child: const Text('비교·저장'),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SlotColumn(
              slots: [
                for (final recipe in recipes)
                  (filled: recipe != null, child: _SlotRecipe(recipe)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 세트 카드의 슬롯 칸: 레시피 이름과 필름 시뮬레이션. 비었으면 "변경 없음".
class _SlotRecipe extends StatelessWidget {
  const _SlotRecipe(this.recipe);

  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final recipe = this.recipe;
    if (recipe == null) {
      return const Text('변경 없음', style: TextStyle(color: AppColors.textMuted));
    }
    final film = recipe.values['filmSimulation'];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          recipe.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        if (film != null)
          Text(
            fieldById['filmSimulation']!.display(film),
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
      ],
    );
  }
}
