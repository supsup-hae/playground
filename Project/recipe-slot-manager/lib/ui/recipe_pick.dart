import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// The one field for picking a recipe for a slot (decision C4,
/// `docs/plans/shared-parts.plan.md`): the camera tab's slot head and the
/// set editor both use it.
///
/// A sunken well, 44 tall: [name] in bold, [film] quiet, a caret. While what
/// was picked is not on the camera yet ([pending]) a red bar marks its left
/// edge, as on a plate's picked row. The menu lists [recipes] with a check by
/// [currentId], the other slots each recipe is in ([usedIn]) and its film;
/// with [allowEmpty] it starts with "비워 둠", which picks null.
class RecipePick extends StatelessWidget {
  const RecipePick({
    super.key,
    required this.name,
    required this.film,
    required this.recipes,
    required this.onPicked,
    this.currentId,
    this.pending = false,
    this.allowEmpty = false,
    this.usedIn,
    this.tooltip = '레시피 고르기',
  });

  /// What the field shows; empty shows "비워 둠", dimmed.
  final String name;
  final String film;
  final List<Recipe> recipes;
  final ValueChanged<Recipe?> onPicked;

  /// The recipe checked in the menu.
  final String? currentId;
  final bool pending;
  final bool allowEmpty;

  /// The other slots a recipe is in, such as `C1, C4`; empty for none.
  final String Function(Recipe recipe)? usedIn;
  final String tooltip;

  static const height = AppControl.touchMin;

  /// The red bar shown while [pending].
  static const pendingKey = ValueKey('recipe-pick-pending');
  static const _empty = '';

  @override
  Widget build(BuildContext context) {
    final blank = name.isEmpty;
    return PopupMenuButton<String>(
      popUpAnimationStyle: coverAnimation(context),
      tooltip: tooltip,
      position: PopupMenuPosition.under,
      onSelected: (id) =>
          onPicked(id == _empty ? null : recipes.firstWhere((r) => r.id == id)),
      itemBuilder: (context) => [
        if (allowEmpty)
          PopupMenuItem(
            value: _empty,
            child: _MenuLine(name: '비워 둠', on: currentId == null),
          ),
        if (recipes.isEmpty && !allowEmpty)
          const PopupMenuItem(enabled: false, child: Text('저장한 레시피가 없습니다')),
        for (final recipe in recipes)
          PopupMenuItem(
            value: recipe.id,
            child: _MenuLine(
              name: recipe.name,
              used: usedIn?.call(recipe) ?? '',
              film: filmOf(recipe.values),
              on: recipe.id == currentId,
            ),
          ),
      ],
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
        child: Stack(
          children: [
            AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fade),
              curve: AppMotion.ease,
              height: height,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: AppDecor.well.copyWith(
                color: pending ? AppColors.surfaceRaised : AppColors.background,
              ),
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  Flexible(
                    child: Text(
                      blank ? '비워 둠' : name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: blank ? AppColors.textDim : AppColors.text,
                      ),
                    ),
                  ),
                  if (!blank && film.isNotEmpty)
                    Flexible(
                      child: Text(
                        film,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppType.dialFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  const Spacer(),
                  const Icon(
                    AppIcons.caretDown,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
            if (pending)
              const Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: 3,
                child: ColoredBox(key: pendingKey, color: AppColors.accent),
              ),
          ],
        ),
      ),
    );
  }
}

/// One menu line: check, name, the other slots it is in, film.
class _MenuLine extends StatelessWidget {
  const _MenuLine({
    required this.name,
    required this.on,
    this.used = '',
    this.film = '',
  });

  final String name;
  final bool on;
  final String used;
  final String film;

  @override
  Widget build(BuildContext context) {
    const quiet = TextStyle(
      fontFamily: AppType.dialFamily,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.6,
      color: AppColors.textMuted,
    );
    return Semantics(
      selected: on,
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        color: on ? AppColors.selectedTint : null,
        child: Row(
          spacing: AppSpacing.md,
          children: [
            SizedBox(
              width: 16,
              child: on
                  ? const Icon(
                      AppIcons.check,
                      size: 16,
                      color: AppColors.accent,
                    )
                  : null,
            ),
            Expanded(
              child: Text(
                name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            if (used.isNotEmpty)
              Text(used, style: quiet.copyWith(color: AppColors.accent)),
            if (film.isNotEmpty) Text(film, style: quiet),
          ],
        ),
      ),
    );
  }
}
