import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// A recipe's values, read only, in the FILM, TONE and WHITE BALANCE plates
/// ([slotSections]); FILM over TONE beside WHITE BALANCE when there is room. Loadout editor and import use it.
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

  /// From this width FILM sits over TONE beside WHITE BALANCE, as on the
  /// editing screen (WideOptions 2-B); the set editor's plates are this wide
  /// beside its photos (A2).
  static const _splitWidth = SlotSplit.plateWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        _ValueGroup group(String title, List<String> ids, {int columns = 1}) =>
            _ValueGroup(
              title: title,
              ids: ids,
              values: values,
              highlighted: highlighted,
              onTap: onTap,
              tappable: tappable,
              columns: columns,
            );
        Widget plate(_ValueGroup g) => PlateCard(title: g.title, child: g);
        if (width < _splitWidth) {
          return Column(
            spacing: AppSpacing.md,
            children: [
              for (final (title, ids) in slotSections) plate(group(title, ids)),
            ],
          );
        }
        final [(filmTitle, filmIds), ...rest] = slotSections;
        return Column(
          spacing: AppSpacing.md,
          children: [
            // Across the whole width FILM's rows sit in two columns.
            plate(
              group(
                filmTitle,
                filmIds,
                columns: width >= AppBreakpoints.split ? 2 : 1,
              ),
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.md,
                children: [
                  for (final (title, ids) in rest)
                    Expanded(child: plate(group(title, ids))),
                ],
              ),
            ),
          ],
        );
      },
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
    this.columns = 1,
  });

  final String title;

  /// Rows split over this many side-by-side columns.
  final int columns;
  final List<String> ids;
  final Map<String, double> values;
  final Set<String> highlighted;
  final ValueChanged<String>? onTap;
  final Set<String>? tappable;

  /// Row names from the design; the rest use the field's English label.
  static const _labels = {'whiteBalance': 'MODE'};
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
    final rows = <Widget>[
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
    ];
    if (columns < 2 || rows.length < 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      );
    }
    final half = (rows.length / 2).ceil();
    Widget part(List<Widget> rows) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: rows,
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          part(rows.sublist(0, half)),
          const VerticalDivider(width: 1, color: AppColors.divider),
          part(rows.sublist(half)),
        ],
      ),
    );
  }
}
