import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/delete_with_undo.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/put_in_slot.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/recipe_photos_plate.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// A recipe looked at beside the list on a wide window (V1, 2026-12-02):
/// its head, its values on read-only FILM / TONE / WHITE BALANCE plates and
/// the PHOTOS plate (beside them when there is room, as in the editor).
/// Nothing here changes a value; [onEdit] ("수정") is the only way into the
/// editor.
class RecipeViewPane extends StatelessWidget {
  const RecipeViewPane({
    super.key,
    required this.library,
    required this.recipe,
    required this.shot,
    required this.setup,
    required this.onEdit,
    required this.onShowPhotos,
    this.session,
  });

  final LibraryStore library;
  final Recipe recipe;

  /// Photos shot with the recipe, newest first.
  final List<IndexedPhoto> shot;
  final PhotosSetup setup;
  final VoidCallback onEdit;
  final VoidCallback onShowPhotos;

  /// With it the head offers to put the values straight into a slot.
  final CameraSession? session;

  static const editKey = ValueKey('recipe-view-edit');

  /// Width from which the three plates stand side by side; from [_twoAcross]
  /// FILM stands beside TONE over WHITE BALANCE.
  static const _threeAcross = 900.0;
  static const _twoAcross = 560.0;

  /// Each plate's rows: set values that mean something for the film and WB.
  List<(String, List<(RecipeField, double)>)> get _plates => [
    for (final (title, ids) in slotSections)
      (
        title,
        [
          for (final id in ids)
            if ((fieldById[id], recipe.values[id])
                case (final field?, final value?)
                when isApplicable(field, recipe.values))
              (field, value),
        ],
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final plates = [
      for (final (title, rows) in _plates)
        if (rows.isNotEmpty)
          PlateCard(
            key: ValueKey('view-plate-$title'),
            title: title,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (field, value) in rows)
                  PlateValueRow(
                    label: field.englishLabel.toUpperCase(),
                    value: field.display(value),
                  ),
              ],
            ),
          ),
    ];
    final photos = RecipePhotosPlate(
      photos: shot,
      setup: setup,
      library: library,
      onShowAll: onShowPhotos,
    );
    final beside =
        !AppBreakpoints.isCompact(context) &&
        AppBreakpoints.hasSideColumn(context);
    final bottom = AppSpacing.md + ShutterBar.insetOf(context);
    final main = ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        bottom,
      ),
      children: [
        _head(context),
        const SizedBox(height: AppSpacing.md),
        if (plates.isEmpty)
          const Text('값 없음', style: TextStyle(color: AppColors.textMuted))
        else
          LayoutBuilder(
            builder: (context, constraints) => _arrange([
              for (final (i, plate) in plates.indexed)
                Reveal(index: i, child: plate),
            ], constraints.maxWidth),
          ),
        if (!beside) ...[const SizedBox(height: AppSpacing.sm), photos],
      ],
    );
    if (!beside) return main;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: main),
        SizedBox(
          width: RecipeEditorPage.asideWidth,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              0,
              AppSpacing.md,
              AppSpacing.md,
              bottom,
            ),
            children: [photos],
          ),
        ),
      ],
    );
  }

  /// Three plates in a row, or FILM beside the other two, or one under
  /// another, by [width].
  Widget _arrange(List<Widget> plates, double width) {
    Widget column(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: children,
    );
    if (width >= _threeAcross) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [for (final plate in plates) Expanded(child: plate)],
      );
    }
    if (width >= _twoAcross && plates.length > 1) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.sm,
        children: [
          Expanded(child: plates.first),
          Expanded(child: column(plates.sublist(1))),
        ],
      );
    }
    return column(plates);
  }

  /// `v3 ● 도쿄 밤 / ETERNA/CINEMA · #밤`, then camera, delete and 수정.
  Widget _head(BuildContext context) {
    final versions = library.versionsOf(recipe.id).length;
    final film = filmOf(recipe.values);
    final tags = recipe.tags.map((t) => '#$t').join(' ');
    final sub = [film, tags].where((t) => t.isNotEmpty).join(' · ');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (versions > 0) ...[
          Text(
            'v$versions',
            style: AppType.dialValue.copyWith(color: AppColors.accent),
          ),
          const SizedBox(width: AppSpacing.md),
        ],
        Padding(
          padding: const EdgeInsets.only(top: 8, right: AppSpacing.sm),
          child: Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              color: filmColor(recipe),
              shape: BoxShape.circle,
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                recipe.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (sub.isNotEmpty)
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textMuted),
                ),
            ],
          ),
        ),
        if (session case final session?)
          AppIconButton(
            label: '카메라에 저장',
            onPressed: recipe.values.isEmpty
                ? null
                : () => putInSlot(
                    context,
                    session,
                    name: recipe.name,
                    values: recipe.values,
                  ),
            icon: const MotionIcon(AppIcons.camera),
          ),
        AppIconButton(
          label: '삭제',
          onPressed: () => deleteWithUndo(
            context,
            name: recipe.name,
            close: false,
            delete: () => library.deleteRecipe(recipe.id),
            restore: () => library.restoreRecipe(recipe.id),
          ),
          icon: const MotionIcon(AppIcons.trash),
        ),
        const SizedBox(width: AppSpacing.sm),
        OutlinedButton.icon(
          key: editKey,
          onPressed: onEdit,
          icon: const MotionIcon(AppIcons.pencilSimple, size: 18),
          label: const Text('수정'),
        ),
      ],
    );
  }
}
