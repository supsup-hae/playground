import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';

/// Changes the photo filter.
typedef FilterChange = void Function(PhotoFilter Function(PhotoFilter f));

/// A filter that is on, shown as a red chip above the results.
typedef ActiveFilter = ({String label, PhotoFilter Function(PhotoFilter) off});

PhotoFilter _noRegion(PhotoFilter f) =>
    f.copyWith(country: () => null, admin: () => null, locality: () => null);

String? _regionLabel(PhotoFilter f) {
  final parts = [?f.country, ?f.admin, ?f.locality];
  return parts.isEmpty ? null : parts.join(' › ');
}

/// Filters that are on. In the log view only year, region and text apply.
List<ActiveFilter> activeFilters(
  PhotoFilter filter,
  List<RecipeUsage> recipes, {
  required bool logs,
}) => [
  if (filter.year case final year?)
    (label: '$year년', off: (f) => f.copyWith(year: () => null)),
  if (_regionLabel(filter) case final region?) (label: region, off: _noRegion),
  if (!logs) ...[
    if (filter.noLocationOnly)
      (label: '위치 없음', off: (f) => f.copyWith(noLocationOnly: false)),
    for (final (:recipe, photos: _) in recipes)
      if (filter.recipes.contains(recipe.id))
        (
          label: recipe.name,
          off: (f) => f.copyWith(recipes: {...f.recipes}..remove(recipe.id)),
        ),
    for (final code in filter.films)
      (
        label: filmName(code),
        off: (f) => f.copyWith(films: {...f.films}..remove(code)),
      ),
  ],
];

/// The filter panels: DATE & PLACE, and for photos RECIPE and FILM. Each is
/// a silver plate whose head can clear it.
class PhotoFilterPanels extends StatelessWidget {
  const PhotoFilterPanels({
    super.key,
    required this.filter,
    required this.facets,
    required this.recipes,
    required this.noLocation,
    required this.logs,
    required this.onChange,
    this.logsOnMap,
  });

  final PhotoFilter filter;
  final PhotoFacets facets;

  /// Library recipes with the photos shot with each.
  final List<RecipeUsage> recipes;

  /// Photos without a location.
  final int noLocation;

  /// True in the log view, where only date and place apply.
  final bool logs;
  final FilterChange onChange;

  /// On the map: whether loadout save places are shown, how many there are,
  /// and how to turn them on or off.
  final ({bool on, int count, VoidCallback toggle})? logsOnMap;

  @override
  Widget build(BuildContext context) {
    final shownRecipes = [
      for (final usage in recipes)
        // A picked recipe stays even with no photos so it can be turned off.
        if (usage.photos.isNotEmpty || filter.recipes.contains(usage.recipe.id))
          usage,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        _panel(
          'DATE & PLACE',
          clear:
              filter.year != null ||
                  _regionLabel(filter) != null ||
                  (!logs && filter.noLocationOnly)
              ? (f) => _noRegion(
                  f.copyWith(year: () => null, noLocationOnly: false),
                )
              : null,
          children: [
            _yearMenu(),
            _regionMenu(),
            if (!logs)
              PhotoFilterRow(
                label: '위치 없음',
                count: noLocation,
                selected: filter.noLocationOnly,
                onTap: () => onChange(
                  (f) => f.copyWith(noLocationOnly: !f.noLocationOnly),
                ),
              ),
            if (logsOnMap case final map?)
              PhotoFilterRow(
                label: '세트 저장 위치',
                count: map.count,
                selected: map.on,
                onTap: map.toggle,
              ),
          ],
        ),
        if (!logs && shownRecipes.isNotEmpty)
          _panel(
            'RECIPE',
            clear: filter.recipes.isEmpty
                ? null
                : (f) => f.copyWith(recipes: const {}),
            children: [
              for (final (:recipe, :photos) in shownRecipes)
                PhotoFilterRow(
                  label: recipe.name,
                  count: photos.length,
                  selected: filter.recipes.contains(recipe.id),
                  onTap: () => onChange(
                    (f) => f.copyWith(
                      recipes: f.recipes.contains(recipe.id)
                          ? ({...f.recipes}..remove(recipe.id))
                          : {...f.recipes, recipe.id},
                    ),
                  ),
                ),
            ],
          ),
        if (!logs && facets.films.isNotEmpty)
          _panel(
            'FILM',
            clear: filter.films.isEmpty
                ? null
                : (f) => f.copyWith(films: const {}),
            children: [
              for (final MapEntry(key: code, value: count)
                  in facets.films.entries)
                PhotoFilterRow(
                  label: filmName(code),
                  count: count,
                  selected: filter.films.contains(code),
                  onTap: () => onChange(
                    (f) => f.copyWith(
                      films: f.films.contains(code)
                          ? ({...f.films}..remove(code))
                          : {...f.films, code},
                    ),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _panel(
    String title, {
    required PhotoFilter Function(PhotoFilter)? clear,
    required List<Widget> children,
  }) => PlateCard(
    title: title,
    trailing: clear == null
        ? null
        : Semantics(
            container: true,
            label: '$title 지우기',
            button: true,
            excludeSemantics: true,
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => onChange(clear),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.plateText,
                  minimumSize: Size(0, AppBreakpoints.tapHeight(context, 24)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                  ),
                  textStyle: AppType.label.copyWith(fontSize: 12),
                ),
                child: const Text('지우기'),
              ),
            ),
          ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.xs,
        children: children,
      ),
    ),
  );

  Widget _yearMenu() => _FilterMenu(
    label: '연도',
    value: filter.year == null ? '전체' : '${filter.year}',
    options: [
      ('전체', () => onChange((f) => f.copyWith(year: () => null))),
      for (final year in facets.years)
        ('$year', () => onChange((f) => f.copyWith(year: () => year))),
    ],
  );

  /// Country, then region, then city: each pick narrows to the next level.
  Widget _regionMenu() {
    final next = switch (filter) {
      PhotoFilter(country: null) => [
        for (final v in facets.countries)
          (v, () => onChange((f) => f.copyWith(country: () => v))),
      ],
      PhotoFilter(admin: null) => [
        for (final v in facets.admins)
          (v, () => onChange((f) => f.copyWith(admin: () => v))),
      ],
      PhotoFilter(locality: null) => [
        for (final v in facets.localities)
          (v, () => onChange((f) => f.copyWith(locality: () => v))),
      ],
      _ => const <(String, VoidCallback)>[],
    };
    return _FilterMenu(
      label: '지역',
      value: _regionLabel(filter) ?? '전체',
      options: [('전체', () => onChange(_noRegion)), ...next],
    );
  }
}

/// A dropdown in a filter panel: name on the left, the picked value right.
class _FilterMenu extends StatelessWidget {
  const _FilterMenu({
    required this.label,
    required this.value,
    required this.options,
  });

  final String label;
  final String value;
  final List<(String, VoidCallback)> options;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: '$label 고르기',
      onSelected: (i) => options[i].$2(),
      itemBuilder: (_) => [
        for (final (i, (option, _)) in options.indexed)
          PopupMenuItem(value: i, child: Text(option)),
      ],
      child: Container(
        height: AppBreakpoints.tapHeight(context, 40),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label,
              ),
            ),
            const Icon(AppIcons.caretDown, size: 14),
          ],
        ),
      ),
    );
  }
}

/// One toggle row in a filter panel: label and count; picked rows are tinted.
class PhotoFilterRow extends StatelessWidget {
  const PhotoFilterRow({
    super.key,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  static const countKey = ValueKey('photo-filter-count');

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : AppColors.text;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 40),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: pickedRow(on: selected),
          child: Row(
            spacing: AppSpacing.md,
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label.copyWith(color: color),
                ),
              ),
              Text(
                '$count',
                key: countKey,
                style: TextStyle(
                  fontFamily: AppType.dialFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: selected ? Colors.white : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A filter that is on, as a red chip. Tapping it turns the filter off.
class ActiveFilterChip extends StatelessWidget {
  const ActiveFilterChip({super.key, required this.label, required this.onOff});

  final String label;
  final VoidCallback onOff;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label 조건 풀기',
      button: true,
      excludeSemantics: true,
      child: Material(
        color: AppColors.chip,
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onOff,
          child: Container(
            height: AppBreakpoints.tapHeight(context, 28),
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.sm,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.sm,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label.copyWith(
                      fontSize: 12,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Icon(AppIcons.x, size: 14, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
