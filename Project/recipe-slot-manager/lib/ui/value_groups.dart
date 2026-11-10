import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// A recipe's values, read only, in the FILM, WHITE BALANCE and TONE plates
/// ([slotSections]); three columns when wide. Loadout editor and import use it.
///
/// [highlighted] paints those field ids; with [onTap] a row can be picked and
/// reports its field id (the WB SHIFT row reports `wbShiftRed`).
class ValueGroups extends StatelessWidget {
  const ValueGroups({
    super.key,
    required this.values,
    this.highlighted = const {},
    this.onTap,
    this.tappable,
  });

  final Map<String, double> values;
  final Set<String> highlighted;
  final ValueChanged<String>? onTap;

  /// Field ids [onTap] applies to. Null means every row.
  final Set<String>? tappable;

  /// From this width the three plates share one head (Figma 27:2).
  static const _joinedWidth = 840.0;

  /// From this width FILM sits over WHITE BALANCE beside TONE (Figma 29:2).
  static const _splitWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final groups = [
      for (final (title, ids) in slotSections)
        _ValueGroup(
          title: title,
          ids: ids,
          values: values,
          highlighted: highlighted,
          onTap: onTap,
          tappable: tappable,
        ),
    ];
    Widget plate(_ValueGroup g) => PlateCard(title: g.title, child: g);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width >= _joinedWidth) return _joined(groups);
        if (width < _splitWidth) {
          return Column(
            spacing: AppSpacing.md,
            children: [for (final g in groups) plate(g)],
          );
        }
        final [film, ...rest] = groups;
        return Column(
          spacing: AppSpacing.md,
          children: [
            plate(film),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [for (final g in rest) Expanded(child: plate(g))],
              ),
            ),
          ],
        );
      },
    );
  }

  /// One plate whose silver head names the three columns (Figma 27:2).
  Widget _joined(List<_ValueGroup> groups) {
    Widget columns(Widget Function(_ValueGroup g) cell) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, g) in groups.indexed)
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: i == 0
                    ? null
                    : const Border(left: BorderSide(color: AppColors.line)),
              ),
              child: cell(g),
            ),
          ),
      ],
    );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: AppDecor.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: const BoxDecoration(gradient: AppDecor.plate),
            child: IntrinsicHeight(
              child: columns(
                (g) => Container(
                  constraints: const BoxConstraints(minHeight: 32),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: Text(
                    g.title,
                    overflow: TextOverflow.ellipsis,
                    style: PlateCard.titleStyle,
                  ),
                ),
              ),
            ),
          ),
          IntrinsicHeight(child: columns((g) => g)),
        ],
      ),
    );
  }
}

class _ValueGroup extends StatelessWidget {
  const _ValueGroup({
    required this.title,
    required this.ids,
    required this.values,
    required this.highlighted,
    required this.onTap,
    required this.tappable,
  });

  final String title;
  final List<String> ids;
  final Map<String, double> values;
  final Set<String> highlighted;
  final ValueChanged<String>? onTap;
  final Set<String>? tappable;

  /// Row names from the design; the rest use the field's English label.
  static const _labels = {
    'whiteBalance': 'MODE',
    'colorChromeFxBlue': 'FX BLUE',
  };
  static const _shiftIds = {'wbShiftRed', 'wbShiftBlue'};

  String _shown(String id) => switch ((fieldById[id], values[id])) {
    (final field?, final v?) => field.display(v),
    _ => '—',
  };

  VoidCallback? _tap(Iterable<String> ids) => switch ((onTap, tappable)) {
    (null, _) => null,
    (final tap?, null) => () => tap(ids.first),
    (final tap?, final only?) => switch (ids.where(only.contains).firstOrNull) {
      final id? => () => tap(id),
      null => null,
    },
  };

  @override
  Widget build(BuildContext context) {
    final fields = [
      for (final id in ids)
        if (fieldById[id] case final field?
            when values.containsKey(id) || isApplicable(field, values))
          field,
    ];
    final hasShift = fields.any((f) => _shiftIds.contains(f.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final field in fields)
          if (!_shiftIds.contains(field.id))
            PlateValueRow(
              label: _labels[field.id] ?? field.englishLabel.toUpperCase(),
              value: _shown(field.id),
              selected: highlighted.contains(field.id),
              onTap: _tap([field.id]),
            ),
        // WB shift shows R and B on one row.
        if (hasShift)
          PlateValueRow(
            label: 'WB SHIFT',
            value: 'R ${_shown('wbShiftRed')}  B ${_shown('wbShiftBlue')}',
            selected: highlighted.any(_shiftIds.contains),
            onTap: _tap(_shiftIds),
          ),
      ],
    );
  }
}
