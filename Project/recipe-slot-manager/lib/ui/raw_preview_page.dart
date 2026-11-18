import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/raw_developer.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/file_pick.dart' as pick;
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/raw_preview_plate.dart';
import 'package:recipe_slot_manager/ui/raw_zoom_page.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// One RAF developed with recipes A and B side by side (Figma 30:2): the file
/// bar, then a plate per recipe with its result and main values.
class RawPreviewPage extends StatefulWidget {
  const RawPreviewPage({
    super.key,
    required this.session,
    required this.library,
    required this.developer,
    this.pickRaf = pick.pickRaf,
  });

  final CameraSession session;
  final LibraryStore library;
  final RawDeveloper developer;
  final Future<pick.PickedFile?> Function() pickRaf;

  @override
  State<RawPreviewPage> createState() => _RawPreviewPageState();
}

/// Width the result JPEGs are decoded at. A 40 MP original decoded as is
/// takes about 160 MB per image.
const _previewWidth = 2048;

/// The two sides compared.
const _sides = ['a', 'b'];

class _RawPreviewPageState extends State<RawPreviewPage> {
  /// Recipe id per side.
  final _recipes = <String, String?>{'a': null, 'b': null};
  final _results = <String, Uint8List?>{'a': null, 'b': null};

  CameraSession get _session => widget.session;

  void _tell(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _loadRaf() async {
    if (!_session.connected) return _tell('카메라를 먼저 연결하세요');
    if (_session.busy) return _tell('카메라 작업이 끝난 뒤 다시 시도하세요');
    final file = await widget.pickRaf();
    if (file == null || !mounted) return;
    setState(() => _results.updateAll((_, _) => null));
    final failure = await _session.run(
      'RAF 보내기',
      () => widget.developer.loadRaf(file.bytes, name: file.name),
    );
    if (!mounted) return;
    if (failure != null) _tell(failure);
    setState(() {});
  }

  Future<void> _develop() async {
    for (final side in _sides) {
      final recipe = widget.library.recipeById(_recipes[side]);
      if (recipe == null) continue;
      Uint8List? jpeg;
      await _session.run('현상 ${side.toUpperCase()}', () async {
        jpeg = await widget.developer.develop(recipe.values);
      });
      if (!mounted) return;
      setState(() => _results[side] = jpeg);
    }
  }

  void _zoom(String shown) {
    final results = <String, RawZoomResult>{
      for (final side in _sides)
        if ((_results[side], widget.library.recipeById(_recipes[side])) case (
          final jpeg?,
          final recipe?,
        ))
          side: (recipe: recipe.name, film: filmOf(recipe.values), jpeg: jpeg),
    };
    if (!results.containsKey(shown)) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => RawZoomPage(results: results, shown: shown),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_session, widget.library]),
      builder: (context, _) {
        final busy = _session.busy;
        final canDevelop =
            widget.developer.rafLoaded &&
            _recipes.values.any((id) => id != null) &&
            !busy;
        final sides = [
          for (final (index, side) in _sides.indexed)
            Reveal(
              index: index,
              child: _RecipeSide(
                side: side,
                recipes: widget.library.recipes,
                recipe: widget.library.recipeById(_recipes[side]),
                result: _results[side],
                enabled: !busy,
                onPick: (id) => setState(() => _recipes[side] = id),
                onZoom: () => _zoom(side),
              ),
            ),
        ];
        return TitledScreen(
          title: ['RAW 미리보기', ?_session.model].join(' '),
          child: ListView(
            children: [
              _RafBar(
                name: widget.developer.rafName,
                size: widget.developer.rafSize,
                connected: _session.connected,
                onConnect: busy ? null : _session.connect,
                onPick: busy ? null : _loadRaf,
                onDevelop: canDevelop ? _develop : null,
              ),
              const SizedBox(height: AppSpacing.md),
              if (AppBreakpoints.isCompact(context)) ...[
                sides.first,
                const SizedBox(height: AppSpacing.md),
                sides.last,
              ] else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.md,
                    children: [for (final side in sides) Expanded(child: side)],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The RAF sent to the camera (name and size), picking another, developing.
class _RafBar extends StatelessWidget {
  const _RafBar({
    required this.name,
    required this.size,
    required this.connected,
    required this.onConnect,
    required this.onPick,
    required this.onDevelop,
  });

  /// Without a camera the picker gives way to a connect button.
  final bool connected;
  final VoidCallback? onConnect;

  final String? name;
  final int? size;
  final VoidCallback? onPick;
  final VoidCallback? onDevelop;

  @override
  Widget build(BuildContext context) {
    final name = this.name;
    final size = this.size;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppDecor.panel,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                name ?? rafStateText(connected),
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: name == null ? AppColors.textMuted : AppColors.text,
                ),
              ),
              if (size != null)
                Text(
                  formatBytes(size),
                  style: AppType.label.copyWith(fontFamily: AppType.dialFamily),
                ),
            ],
          ),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              // The camera develops the RAF: connect first, then pick one.
              if (!connected)
                StateIcon(
                  icon: AppIcons.plugs,
                  label: connectCameraText,
                  onPressed: onConnect,
                )
              else
                StateIcon(
                  icon: AppIcons.folderOpen,
                  label: name == null ? 'RAF 고르기' : '다른 RAF 고르기',
                  onPressed: onPick,
                ),
              FilledButton.icon(
                onPressed: onDevelop,
                icon: const MotionIcon(AppIcons.aperture, size: 18),
                label: const Text('A·B 현상'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One compared recipe: its plate with the recipe menu, the developed result
/// and the main values.
class _RecipeSide extends StatelessWidget {
  const _RecipeSide({
    required this.side,
    required this.recipes,
    required this.recipe,
    required this.result,
    required this.enabled,
    required this.onPick,
    required this.onZoom,
  });

  final String side;
  final List<Recipe> recipes;
  final Recipe? recipe;
  final Uint8List? result;
  final bool enabled;
  final ValueChanged<String?> onPick;
  final VoidCallback onZoom;

  @override
  Widget build(BuildContext context) {
    final name = side.toUpperCase();
    final result = this.result;
    return PlateCard(
      title: '레시피 $name',
      titleColor: AppColors.chip,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            _RecipeMenu(
              key: ValueKey('recipe-$side'),
              recipes: recipes,
              recipe: recipe,
              onPick: enabled ? onPick : null,
            ),
            AspectRatio(
              aspectRatio: 3 / 2,
              child: result == null
                  ? const _Placeholder('결과 없음')
                  : Semantics(
                      container: true,
                      button: true,
                      label: '결과 $name 크게 보기',
                      child: GestureDetector(
                        key: ValueKey('result-$side'),
                        onTap: onZoom,
                        child: Image.memory(
                          result,
                          cacheWidth: _previewWidth,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) =>
                              const _Placeholder('이미지를 열 수 없습니다'),
                        ),
                      ),
                    ),
            ),
            if (recipe case final recipe?) _ValueGrid(recipe.values),
          ],
        ),
      ),
    );
  }
}

/// The recipe menu: a silver bar with the name in red and the film.
class _RecipeMenu extends StatelessWidget {
  const _RecipeMenu({
    super.key,
    required this.recipes,
    required this.recipe,
    required this.onPick,
  });

  final List<Recipe> recipes;
  final Recipe? recipe;
  final ValueChanged<String?>? onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.plate,
        borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
      ),
      child: DropdownButton<String>(
        value: recipe?.id,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        iconEnabledColor: AppColors.plateText,
        dropdownColor: AppColors.surfaceRaised,
        hint: Text(
          recipes.isEmpty ? '레시피 없음' : '레시피 고르기',
          style: const TextStyle(color: AppColors.plateMuted),
        ),
        onChanged: onPick,
        selectedItemBuilder: (_) => [
          for (final r in recipes)
            Row(
              spacing: AppSpacing.sm,
              children: [
                Expanded(
                  child: Text(
                    r.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.chip,
                    ),
                  ),
                ),
                Text(
                  filmOf(r.values),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.plateMuted,
                  ),
                ),
              ],
            ),
        ],
        items: [
          for (final r in recipes)
            DropdownMenuItem(
              value: r.id,
              child: Text(r.name, overflow: TextOverflow.ellipsis),
            ),
        ],
      ),
    );
  }
}

/// The values that change a picture most, two rows of four.
class _ValueGrid extends StatelessWidget {
  const _ValueGrid(this.values);

  final Map<String, double> values;

  static const _shown = [
    ('FILM', 'filmSimulation'),
    ('DR', 'dynamicRange'),
    ('GRAIN', 'grain'),
    ('WB', 'whiteBalance'),
    ('HIGHLIGHT', 'highlight'),
    ('SHADOW', 'shadow'),
    ('COLOR', 'color'),
    ('CLARITY', 'clarity'),
  ];

  @override
  Widget build(BuildContext context) {
    Widget cell(String label, String id) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppType.label.copyWith(fontFamily: AppType.dialFamily),
        ),
        Text(
          switch ((fieldById[id], values[id])) {
            (final field?, final v?) => field.display(v),
            _ => '—',
          },
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.dialValue.copyWith(fontSize: 18),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          for (var row = 0; row < _shown.length; row += 4)
            Row(
              spacing: AppSpacing.sm,
              children: [
                for (final (label, id) in _shown.sublist(row, row + 4))
                  Expanded(child: cell(label, id)),
              ],
            ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: AppDecor.well,
    child: Center(
      child: Text(message, style: const TextStyle(color: AppColors.textMuted)),
    ),
  );
}
