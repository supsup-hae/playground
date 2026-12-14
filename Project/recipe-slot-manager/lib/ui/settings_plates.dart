import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/field_editor.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// The FILM, WHITE BALANCE and TONE plates of one setting (Figma 23:2, 28:2).
/// FILM spans the width; WHITE BALANCE and TONE sit side by side when there
/// is room. Values that differ from [camera] are shown on silver rows.
class SettingsPlates extends StatelessWidget {
  const SettingsPlates({
    super.key,
    required this.values,
    required this.camera,
    required this.picked,
    required this.onPick,
    required this.onChanged,
    required this.rowKey,
    this.unsetText = '카메라 값을 읽지 못했습니다',
    this.onClear,
    this.unknown = const {},
    this.fit = false,
    this.bottomInset = 0,
    this.onReread,
  });

  /// See [SlotSection.onReread].
  final VoidCallback? onReread;

  /// With [fit]: room kept free under the plates (the save shutter); when
  /// the plates do not fit, they scroll into it instead.
  final double bottomInset;

  /// Laid out at the height it is given, with nothing to scroll (a recipe
  /// editor on a large window, 2026-12-02): value rows between
  /// [_fitRowMin] and 40 tall, FILM at its height for them, and TONE with
  /// WHITE BALANCE taking the rest. Needs [minFitHeight] and the width for
  /// WHITE BALANCE beside TONE; otherwise the plates stack as usual.
  final bool fit;

  /// See [SlotSection.unknown].
  final Map<String, int> unknown;

  /// See [SlotSection.unsetText] and [SlotSection.onClear].
  final String unsetText;
  final ValueChanged<RecipeField>? onClear;

  static Key plateKey(String title) => ValueKey('plate-$title');

  /// The WB shift grid. Tests tap it.
  static const wbShiftKey = ValueKey('wb-shift-grid');

  /// Width under which WHITE BALANCE and TONE stack.
  /// TONE's rows and dial, then WHITE BALANCE's list and shift grid (the
  /// grid is wider on the Mac, where its readout stands beside it).
  static double get _sideBySide => math.max(
    900.0,
    _toneRows +
        SlotSection.editorMinWidth +
        AppDecor.panel.padding.horizontal +
        AppSpacing.sm +
        _WhiteBalancePlate._listWidth +
        1 +
        _WbShift.width,
  );

  /// TONE's value rows. Beside WHITE BALANCE the plate is only these and
  /// its dial; WHITE BALANCE takes the rest of the width (E6-a).
  static const _toneRows = 260.0;

  /// The values to edit and the values they are compared with.
  final Map<String, double> values;
  final Map<String, double> camera;

  /// The picked row of each plate, by plate title. Missing means the first.
  final Map<String, String> picked;
  final void Function(String plate, String fieldId) onPick;
  final void Function(RecipeField field, double value) onChanged;
  final Key Function(String fieldId) rowKey;

  List<RecipeField> _fields(String title) => [
    for (final (t, ids) in slotSections)
      if (t == title)
        for (final id in ids)
          if (fieldById[id] case final field? when isApplicable(field, values))
            field,
  ];

  Widget _section(
    String title, {
    double rowsWidth = 280,
    double? rowHeight,
    bool fill = false,
  }) {
    final fields = _fields(title);
    final id = picked[title];
    return SlotSection(
      key: plateKey(title),
      title: title,
      fields: fields,
      values: values,
      camera: camera,
      picked: fields.any((f) => f.id == id) ? id! : fields.first.id,
      rowsWidth: rowsWidth,
      rowKey: rowKey,
      onPick: (fieldId) => onPick(title, fieldId),
      onChanged: onChanged,
      unsetText: unsetText,
      onClear: onClear,
      unknown: unknown,
      rowHeight: rowHeight,
      fill: fill,
      onReread: onReread,
    );
  }

  /// Fitted rows are never lower than a desktop control.
  static const _fitRowMin = AppControl.desktopHeight;

  /// What FILM's film list and TONE's dial need beside their rows
  /// (measured at 1920 wide, 2026-12-02; touch controls are taller).
  static double get _filmEditor => _WbShift.touch ? 296 : 224;
  static const _toneEditor = 244.0;

  static double get _plateFrame =>
      PlateCard.headHeight + (AppDecor.panel.border?.dimensions.vertical ?? 0);

  /// The least height at which [fit] lays the plates out without scrolling
  /// anything but TONE's rows inside their card.
  static double minFitHeight(
    BuildContext context,
    Map<String, double> values,
  ) =>
      _filmHeight(_fitRowMin, values) +
      AppSpacing.sm +
      _besideMin(context, values);

  static int _count(String title, Map<String, double> values) => [
    for (final (t, ids) in slotSections)
      if (t == title)
        for (final id in ids)
          if (fieldById[id] case final f? when isApplicable(f, values)) f,
  ].length;

  static double _filmHeight(double row, Map<String, double> values) =>
      _plateFrame + math.max(row * _count('FILM', values), _filmEditor);

  static double _besideMin(BuildContext context, Map<String, double> values) =>
      math.max(
        _plateFrame + _toneEditor,
        _plateFrame +
            math.max(
              _WbShift.minBody(context),
              _WhiteBalancePlate.minListBody(context, values),
            ),
      );

  Widget _fitted(BuildContext context, BoxConstraints constraints) {
    final whiteBalance = _WhiteBalancePlate(
      key: plateKey('WHITE BALANCE'),
      values: values,
      onChanged: onChanged,
      onClear: onClear,
      unknownMode: unknown['whiteBalance'],
      fit: true,
    );
    // Rows share the height evenly, but FILM never leaves TONE and WHITE
    // BALANCE less than they need.
    final film = _count('FILM', values);
    final rows = film + _count('TONE', values);
    final room = constraints.maxHeight - 2 * _plateFrame - AppSpacing.sm;
    final filmRoom =
        constraints.maxHeight -
        AppSpacing.sm -
        _besideMin(context, values) -
        _plateFrame;
    final filmRow = math
        .min(room / rows, filmRoom / film)
        .clamp(_fitRowMin, 40.0)
        .toDouble();
    // FILM can be taller than its rows (its editor), so TONE gets what is
    // left and both use the smaller row to stay alike.
    final toneRoom =
        constraints.maxHeight -
        AppSpacing.sm -
        _filmHeight(filmRow, values) -
        _plateFrame;
    final row = math.min(
      filmRow,
      (toneRoom / _count('TONE', values)).clamp(_fitRowMin, 40.0).toDouble(),
    );
    final toneWidth =
        _toneRows +
        SlotSection.editorMinWidth +
        AppDecor.panel.padding.horizontal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Reveal(
          child: SizedBox(
            height: _filmHeight(row, values),
            child: _section('FILM', rowHeight: row, fill: true),
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              SizedBox(
                width: toneWidth,
                child: Reveal(
                  index: 1,
                  child: _section(
                    'TONE',
                    rowsWidth: _toneRows,
                    rowHeight: row,
                    fill: true,
                  ),
                ),
              ),
              Expanded(child: Reveal(index: 2, child: whiteBalance)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (fit) {
      return LayoutBuilder(
        builder: (context, constraints) =>
            constraints.maxWidth >= _sideBySide &&
                constraints.maxHeight.isFinite &&
                constraints.maxHeight - bottomInset >=
                    minFitHeight(context, values)
            ? Padding(
                padding: EdgeInsets.only(bottom: bottomInset),
                child: LayoutBuilder(builder: _fitted),
              )
            : SingleChildScrollView(
                padding: EdgeInsets.only(bottom: bottomInset),
                child: _stacked(context),
              ),
      );
    }
    return _stacked(context);
  }

  Widget _stacked(BuildContext context) {
    final whiteBalance = _WhiteBalancePlate(
      key: plateKey('WHITE BALANCE'),
      values: values,
      onChanged: onChanged,
      onClear: onClear,
      unknownMode: unknown['whiteBalance'],
    );
    final tone = _section('TONE', rowsWidth: _toneRows);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Reveal(child: _section('FILM')),
          if (constraints.maxWidth >= _sideBySide)
            // WHITE BALANCE takes TONE's height: its mode list scrolls and
            // the shift grid is sized to what is left (WB B1, 2026-12-01).
            _BesideAtHeight(
              firstWidth:
                  _toneRows +
                  SlotSection.editorMinWidth +
                  AppDecor.panel.padding.horizontal,
              gap: AppSpacing.sm,
              minHeight:
                  PlateCard.headHeight +
                  (AppDecor.panel.border?.dimensions.vertical ?? 0) +
                  math.max(
                    _WbShift.minBody(context),
                    _WhiteBalancePlate.minListBody(context, values),
                  ),
              children: [
                Reveal(index: 1, child: tone),
                Reveal(index: 2, child: whiteBalance.fitted()),
              ],
            )
          else ...[
            Reveal(index: 1, child: tone),
            Reveal(index: 2, child: whiteBalance),
          ],
        ],
      ),
    );
  }
}

/// WHITE BALANCE plate (Figma 23:194): the mode list with FL 1–3 under it, and
/// the WB shift grid (across R, up B) with arrow steppers.
class _WhiteBalancePlate extends StatelessWidget {
  const _WhiteBalancePlate({
    super.key,
    required this.values,
    required this.onChanged,
    required this.onClear,
    required this.unknownMode,
    this.fit = false,
  });

  /// Laid out at a height it is given (beside TONE): the mode list scrolls,
  /// the colour temperature sits under it, and the grid fills the rest.
  final bool fit;

  _WhiteBalancePlate fitted() => _WhiteBalancePlate(
    key: key,
    values: values,
    onChanged: onChanged,
    onClear: onClear,
    unknownMode: unknownMode,
    fit: true,
  );

  final Map<String, double> values;
  final void Function(RecipeField field, double value) onChanged;
  final ValueChanged<RecipeField>? onClear;

  /// The camera's WB code when the app cannot name it.
  final int? unknownMode;

  /// Fields this plate sets; clearing the plate clears them all.
  static const _ids = [
    'whiteBalance',
    'colorTemperature',
    'wbShiftRed',
    'wbShiftBlue',
  ];

  static const _fluorescent = [0x8001, 0x8002, 0x8003];
  static const _listWidth = 184.0;

  /// Room under the list for the colour temperature scale and FL 1–3, and
  /// the list rows always shown (measured, 2026-12-01).
  static const _kelvinHeight = 96.0, _flHeight = 78.0, _listRows = 3;

  /// The least body height beside TONE: with the colour temperature scale
  /// under the list, at least [_listRows] modes stay in view.
  static double minListBody(BuildContext context, Map<String, double> values) {
    if (values['whiteBalance'] != wbColorTemperature) return 0;
    final row = AppBreakpoints.tapHeight(context, 30) + 2;
    return AppSpacing.sm +
        row * _listRows +
        AppSpacing.sm +
        _kelvinHeight +
        AppSpacing.sm +
        _flHeight +
        AppSpacing.md;
  }

  /// The field's pickable modes, with FLUORESCENT LIGHT-1–3 as one row
  /// (FL 1–3 sit under the list). An unconfirmed mode shows only while held.
  static List<(int, String)> _modes(int? wb) => [
    for (final (code, name)
        in (fieldById['whiteBalance']! as ChoiceField).pickable(wb?.toDouble()))
      if (!_fluorescent.skip(1).contains(code))
        (
          code,
          code == _fluorescent.first
              ? 'FLUORESCENT LIGHT'
              // Cut off in the list otherwise; the same short name as the
              // plate rows use (N4).
              : code == wbColorTemperature
              ? 'COLOR TEMP.'
              : name,
        ),
  ];

  void _set(String id, double value) => onChanged(fieldById[id]!, value);

  void _clearAll() {
    final clear = onClear;
    if (clear == null) return;
    for (final id in _ids) {
      if (values.containsKey(id)) clear(fieldById[id]!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final wb = values['whiteBalance']?.toInt();
    final fluorescent = _fluorescent.contains(wb);
    final temperature = fieldById['colorTemperature']!;
    final compact = AppBreakpoints.isCompact(context);
    final modeList = KnobSelector<int>(
      label: '화이트 밸런스',
      showLabel: false,
      axis: Axis.vertical,
      scroll: fit,
      // Phones: lower rows so the list and the grid fit one screen
      // (2026-12-01, asked for despite the 44px touch rule).
      rowHeight: compact ? 30 : null,
      options: _modes(wb),
      value: fluorescent ? 0x8001 : wb,
      onChanged: (v) => _set('whiteBalance', v.toDouble()),
      onUnpick: onClear == null ? null : _clearAll,
    );
    // The camera's mode the app cannot name stands at the top of the list,
    // where the picked mode would show (N4).
    final unknownNote = unknownMode != null && wb == null
        ? _UnknownMode(unknownMode!)
        : null;
    // Only a slot's blank is a value that was not read (see SlotSection).
    final badge = onClear == null
        ? UnreadBadge(
            UnreadBadge.countOf([
              'whiteBalance',
              // Kelvin is read only while the mode is colour temperature.
              if (wb == wbColorTemperature) 'colorTemperature',
              'wbShiftRed',
              'wbShiftBlue',
            ], values),
          )
        : null;
    final fl = KnobSelector<int>(
      label: '형광등',
      showLabel: false,
      equalWidths: true,
      enabled: fluorescent,
      options: [
        for (final (i, code) in _fluorescent.indexed) (code, 'FL ${i + 1}'),
      ],
      value: fluorescent ? wb : null,
      onChanged: (v) => _set('whiteBalance', v.toDouble()),
    );
    final kelvin = wb == wbColorTemperature
        ? FieldValueEditor(
            field: temperature,
            value: values[temperature.id] ?? fieldStartValue(temperature),
            onChanged: (v) => _set(temperature.id, v),
          )
        : null;
    const pad = EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.md,
      AppSpacing.md,
    );
    final shift = _WbShift(
      red: values['wbShiftRed'],
      blue: values['wbShiftBlue'],
      onChanged: _set,
      arrows: _WbShift.touch,
    );
    if (fit) {
      // Beside TONE at its height: the list scrolls, the colour temperature
      // sits under it (the plate keeps TONE's height), FL 1–3 at the foot;
      // the grid takes the height left on the right.
      return PlateCard(
        title: 'WHITE BALANCE',
        trailing: badge,
        fill: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _listWidth,
              child: Padding(
                padding: pad,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    ?unknownNote,
                    Expanded(child: modeList),
                    ?kelvin,
                    fl,
                  ],
                ),
              ),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: AppColors.line)),
                ),
                child: LayoutBuilder(
                  builder: (context, box) => Align(
                    alignment: Alignment.topCenter,
                    child: _WbShift(
                      red: values['wbShiftRed'],
                      blue: values['wbShiftBlue'],
                      onChanged: _set,
                      arrows: _WbShift.touch,
                      height: box.maxHeight,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final modes = Padding(
      padding: pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [?unknownNote, modeList, fl],
      ),
    );
    return PlateCard(
      title: 'WHITE BALANCE',
      trailing: badge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < _listWidth + _WbShift.width) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    modes,
                    const Divider(height: 1),
                    Center(child: shift),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: _listWidth, child: modes),
                  Expanded(
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        border: Border(left: BorderSide(color: AppColors.line)),
                      ),
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: shift,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
          if (kelvin != null) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: kelvin,
            ),
          ],
        ],
      ),
    );
  }
}

/// The mode the camera holds that the app cannot name, as a picked row:
/// `알 수 없는 값` with its code beside it, to be looked up.
class _UnknownMode extends StatelessWidget {
  const _UnknownMode(this.raw);

  final int raw;

  @override
  Widget build(BuildContext context) => Semantics(
    label: unknownCodeText(raw),
    excludeSemantics: true,
    child: Container(
      height: AppBreakpoints.tapHeight(context, 30),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.selectedTint,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.accent),
      ),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          const Expanded(
            child: Text(
              '알 수 없는 값',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: AppColors.text),
            ),
          ),
          Text(
            '0x${propLabel(raw)}',
            style: AppType.numeric.copyWith(
              fontSize: 12,
              color: AppColors.textDim,
            ),
          ),
        ],
      ),
    ),
  );
}

/// WB shift: a 19×19 dot grid (−9…+9 each way) where across is R and up is
/// B. Tap or drag on the grid; the arrow keys step it once it has focus.
/// With [arrows] (touch screens) B arrows sit on the left and R arrows under
/// it; without (the Mac, a pointer) the grid is pressed directly and the
/// values stand on its left (WB B1, 2026-12-01).
class _WbShift extends StatelessWidget {
  const _WbShift({
    required this.red,
    required this.blue,
    required this.onChanged,
    required this.arrows,
    this.height,
  });

  /// Touch screens keep the arrow buttons; a pointer presses the grid.
  static bool get touch => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };

  /// Room the grid column needs: padding, B arrows, gap, grid, padding.
  /// The grid's least width with what stands on its left: the B arrows on
  /// touch screens, the R and B readout on the Mac.
  static double get width =>
      AppSpacing.md * 2 +
      (touch ? _arrowWidth : _readoutWidth) +
      AppSpacing.sm +
      _grid;
  static const _grid = 192.0;
  static const _arrowWidth = 36.0;
  static const _cell = 10.0;
  static const _maxCell = 14.0;
  static const _limit = 9;
  static const _readoutWidth = 76.0;
  static const _readoutHeight = 24.0;
  static const _top = AppSpacing.sm, _bottom = AppSpacing.md;

  /// Phones: larger cells, so one step is easier to hit with a finger.
  static const _phoneCell = 14.0;

  /// The least body height for the smallest grid ([_cell]).
  static double minBody(BuildContext context) =>
      _top + _bottom + _cell * (_limit * 2 + 1) + 2 + _arrowRows(context);

  /// Height taken by the readout row and the R arrows when [touch].
  static double _arrowRows(BuildContext context) => touch
      ? _readoutHeight +
            AppSpacing.sm * 2 +
            AppBreakpoints.tapHeight(context, 32)
      : 0;

  final double? red;
  final double? blue;
  final void Function(String id, double value) onChanged;
  final bool arrows;

  /// The height it is given (beside TONE): the grid is sized to fill it.
  final double? height;

  /// The cell size for [room] across and [height] down.
  double _cellOf(BuildContext context, double room) {
    final side = arrows
        ? AppBreakpoints.tapHeight(context, _arrowWidth)
        : _readoutWidth;
    final across = (room - side - AppSpacing.sm - 2) / (_limit * 2 + 1);
    if (height case final h?) {
      final down =
          (h - _top - _bottom - 2 - (arrows ? _arrowRows(context) : 0)) /
          (_limit * 2 + 1);
      return across.clamp(_cell, _maxCell) < down.clamp(_cell, _maxCell)
          ? across.floorToDouble().clamp(_cell, _maxCell)
          : down.floorToDouble().clamp(_cell, _maxCell);
    }
    if (!AppBreakpoints.isCompact(context)) return _cell;
    return across.floorToDouble().clamp(_cell, _phoneCell);
  }

  String _shown(String id, double? v) =>
      v == null ? '—' : fieldById[id]!.display(v).replaceFirst('-', '−');

  void _step(String id, double? from, int by) =>
      onChanged(id, ((from ?? 0) + by).clamp(-_limit, _limit).toDouble());

  void _pointAt(Offset local, double cellSize, double grid) {
    int cell(double d) => (d / cellSize).round().clamp(-_limit, _limit);
    final r = cell(local.dx - grid / 2);
    final b = -cell(local.dy - grid / 2);
    if (r != red) onChanged('wbShiftRed', r.toDouble());
    if (b != blue) onChanged('wbShiftBlue', b.toDouble());
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _step('wbShiftRed', red, -1);
      case LogicalKeyboardKey.arrowRight:
        _step('wbShiftRed', red, 1);
      case LogicalKeyboardKey.arrowUp:
        _step('wbShiftBlue', blue, 1);
      case LogicalKeyboardKey.arrowDown:
        _step('wbShiftBlue', blue, -1);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _build(context, constraints.maxWidth - AppSpacing.md * 2),
  );

  Widget _gridView(
    BuildContext context,
    double cell,
    double grid,
    String shown,
  ) => Focus(
    onKeyEvent: _onKey,
    child: Builder(
      builder: (context) {
        final focused = Focus.of(context).hasFocus;
        return Semantics(
          label: 'WB 시프트, 가로 R 세로 B',
          value: shown,
          child: GestureDetector(
            key: SettingsPlates.wbShiftKey,
            onTapDown: (d) {
              Focus.of(context).requestFocus();
              _pointAt(d.localPosition, cell, grid);
            },
            onPanUpdate: (d) => _pointAt(d.localPosition, cell, grid),
            child: MouseRegion(
              cursor: SystemMouseCursors.precise,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: focused
                      ? Border.all(color: AppColors.focus, width: 2)
                      : null,
                ),
                // The marker glides to a new point rather than jumps.
                child: TweenAnimationBuilder<Offset>(
                  tween: Tween(end: Offset(red ?? 0, blue ?? 0)),
                  duration: AppMotion.of(context, AppMotion.move),
                  curve: AppMotion.ease,
                  builder: (context, at, _) => CustomPaint(
                    size: Size.square(grid),
                    painter: _GridPainter(
                      red: red == null ? null : at.dx,
                      blue: blue == null ? null : at.dy,
                      cell: cell,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _build(BuildContext context, double room) {
    final cell = _cellOf(context, room);
    // Nineteen cells and the 1px frame each side, as in the 192px grid.
    final grid = cell * (_limit * 2 + 1) + 2;
    final shown =
        'R ${_shown('wbShiftRed', red)}  B ${_shown('wbShiftBlue', blue)}';
    const padding = EdgeInsets.fromLTRB(
      AppSpacing.md,
      _top,
      AppSpacing.md,
      _bottom,
    );
    const name = TextStyle(
      fontFamily: AppType.dialFamily,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.4,
      color: AppColors.textMuted,
    );
    const number = TextStyle(
      fontFamily: AppType.dialFamily,
      fontSize: 18,
      fontWeight: FontWeight.w700,
      fontFeatures: [FontFeature.tabularFigures()],
      color: AppColors.text,
    );
    if (!arrows) {
      return Padding(
        padding: padding,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            SizedBox(
              width: _readoutWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  const Text('WB SHIFT', style: name),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'R ${_shown('wbShiftRed', red)}',
                      style: number,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'B ${_shown('wbShiftBlue', blue)}',
                      style: number,
                    ),
                  ),
                ],
              ),
            ),
            _gridView(context, cell, grid, shown),
          ],
        ),
      );
    }
    final arrow = AppBreakpoints.tapHeight(context, _arrowWidth);
    return Padding(
      padding: padding,
      child: SizedBox(
        width: arrow + AppSpacing.sm + grid,
        child: Column(
          spacing: AppSpacing.sm,
          children: [
            SizedBox(
              height: _readoutHeight,
              child: Row(
                children: [
                  const Text('WB SHIFT', style: name),
                  // Large text sizes would push the value past the grid.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(shown, style: number),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                Column(
                  spacing: AppSpacing.sm,
                  children: [
                    _Arrow(
                      tooltip: 'B 높이기',
                      quarterTurns: 2,
                      onTap: () => _step('wbShiftBlue', blue, 1),
                    ),
                    const _AxisName('B'),
                    _Arrow(
                      tooltip: 'B 낮추기',
                      quarterTurns: 0,
                      onTap: () => _step('wbShiftBlue', blue, -1),
                    ),
                  ],
                ),
                _gridView(context, cell, grid, shown),
              ],
            ),
            Padding(
              padding: EdgeInsets.only(left: arrow + AppSpacing.sm),
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  _Arrow(
                    tooltip: 'R 낮추기',
                    quarterTurns: 1,
                    onTap: () => _step('wbShiftRed', red, -1),
                  ),
                  const SizedBox(width: 24, child: _AxisName('R')),
                  _Arrow(
                    tooltip: 'R 높이기',
                    quarterTurns: 3,
                    onTap: () => _step('wbShiftRed', red, 1),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two children side by side: the first at [firstWidth] and its own height,
/// the second filling the rest of the width at the first's height (at least
/// [minHeight]). WHITE BALANCE beside TONE (WB B1).
class _BesideAtHeight extends MultiChildRenderObjectWidget {
  const _BesideAtHeight({
    required this.firstWidth,
    required this.gap,
    required this.minHeight,
    required super.children,
  });

  final double firstWidth;
  final double gap;
  final double minHeight;

  @override
  _RenderBesideAtHeight createRenderObject(BuildContext context) =>
      _RenderBesideAtHeight(firstWidth, gap, minHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderBesideAtHeight renderObject,
  ) => renderObject
    ..firstWidth = firstWidth
    ..gap = gap
    ..minHeight = minHeight;
}

class _BesideParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderBesideAtHeight extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BesideParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BesideParentData> {
  _RenderBesideAtHeight(this._firstWidth, this._gap, this._minHeight);

  double _firstWidth, _gap, _minHeight;

  set firstWidth(double v) {
    if (v == _firstWidth) return;
    _firstWidth = v;
    markNeedsLayout();
  }

  set gap(double v) {
    if (v == _gap) return;
    _gap = v;
    markNeedsLayout();
  }

  set minHeight(double v) {
    if (v == _minHeight) return;
    _minHeight = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BesideParentData) {
      child.parentData = _BesideParentData();
    }
  }

  @override
  void performLayout() {
    final first = firstChild!;
    final second = childAfter(first)!;
    first.layout(
      BoxConstraints.tightFor(width: _firstWidth),
      parentUsesSize: true,
    );
    // Both plates end on the same line when WHITE BALANCE needs more room.
    // A least height, not a set one: TONE's content can still grow (an
    // editor opening) and then both follow it.
    if (first.size.height < _minHeight) {
      first.layout(
        BoxConstraints(
          minWidth: _firstWidth,
          maxWidth: _firstWidth,
          minHeight: _minHeight,
        ),
        parentUsesSize: true,
      );
    }
    final height = first.size.height;
    final rest = constraints.maxWidth - _firstWidth - _gap;
    second.layout(
      BoxConstraints.tightFor(width: rest < 0 ? 0 : rest, height: height),
    );
    (first.parentData! as _BesideParentData).offset = Offset.zero;
    (second.parentData! as _BesideParentData).offset = Offset(
      _firstWidth + _gap,
      0,
    );
    size = constraints.constrain(Size(constraints.maxWidth, height));
  }

  @override
  double computeMinIntrinsicHeight(double width) => _heightFor();

  @override
  double computeMaxIntrinsicHeight(double width) => _heightFor();

  double _heightFor() {
    final h = firstChild!.getMaxIntrinsicHeight(_firstWidth);
    return h < _minHeight ? _minHeight : h;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

class _AxisName extends StatelessWidget {
  const _AxisName(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Text(
    name,
    textAlign: TextAlign.center,
    style: const TextStyle(
      fontFamily: AppType.dialFamily,
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: AppColors.textMuted,
    ),
  );
}

/// A framed arrow button around a down caret turned by [quarterTurns].
class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.tooltip,
    required this.quarterTurns,
    required this.onTap,
  });

  final String tooltip;
  final int quarterTurns;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          width: AppBreakpoints.tapHeight(context, _WbShift._arrowWidth),
          height: AppBreakpoints.tapHeight(context, 32),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.line),
          ),
          child: Center(
            child: RotatedBox(
              quarterTurns: quarterTurns,
              child: const CustomPaint(
                size: Size.square(12),
                painter: _CaretPainter(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filled down caret, the shape of the Figma arrows (Phosphor caret-down-fill).
class _CaretPainter extends CustomPainter {
  const _CaretPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 12;
    final path = Path()
      ..moveTo(2.25 * s, 4.125 * s)
      ..lineTo(9.75 * s, 4.125 * s)
      ..lineTo(6 * s, 8.625 * s)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.text
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_CaretPainter old) => false;
}

/// The shift grid: a dot per cell, the R and B axes as lines through the
/// centre with a tick every third step, and the picked cell as a red dot
/// in a light ring with lines dropped to both axes.
class _GridPainter extends CustomPainter {
  const _GridPainter({
    required this.red,
    required this.blue,
    required this.cell,
  });

  final double? red;
  final double? blue;
  final double cell;

  double get _cell => cell;
  static const _limit = _WbShift._limit;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final frame = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      const Radius.circular(AppRadius.md),
    );
    canvas
      ..drawRRect(frame, Paint()..color = AppColors.background)
      ..drawRRect(
        frame,
        Paint()
          ..color = AppColors.line
          ..style = PaintingStyle.stroke,
      );
    final c = rect.center;
    final dot = Paint()..color = AppColors.lineStrong;
    for (var x = -_limit; x <= _limit; x++) {
      for (var y = -_limit; y <= _limit; y++) {
        if (x == 0 || y == 0) continue;
        canvas.drawCircle(c + Offset(x * _cell, y * _cell), 1, dot);
      }
    }
    // The axes are lines, not rows of dots, so they read at a glance.
    final axis = Paint()
      ..color = AppColors.faint
      ..strokeWidth = 1;
    final reach = _limit * _cell + _cell / 2;
    canvas
      ..drawLine(c - Offset(reach, 0), c + Offset(reach, 0), axis)
      ..drawLine(c - Offset(0, reach), c + Offset(0, reach), axis);
    for (var step = -_limit; step <= _limit; step += 3) {
      if (step == 0) continue;
      final d = step * _cell;
      canvas
        ..drawLine(c + Offset(d, -3), c + Offset(d, 3), axis)
        ..drawLine(c + Offset(-3, d), c + Offset(3, d), axis);
    }
    canvas.drawCircle(c, 2.5, Paint()..color = AppColors.textMuted);
    final r = red, b = blue;
    if (r == null || b == null) return;
    final at = c + Offset(r * _cell, -b * _cell);
    final drop = Paint()
      ..color = AppColors.accent.withValues(alpha: 0.6)
      ..strokeWidth = 1;
    canvas
      ..drawLine(at, Offset(c.dx, at.dy), drop)
      ..drawLine(at, Offset(at.dx, c.dy), drop);
    final radius = _cell / 2 + 1;
    canvas
      ..drawCircle(at, radius + 3, Paint()..color = AppColors.background)
      ..drawCircle(
        at,
        radius + 2,
        Paint()
          ..color = AppColors.text
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..drawCircle(at, radius, Paint()..color = AppColors.accent);
  }

  @override
  bool shouldRepaint(_GridPainter old) =>
      old.red != red || old.blue != blue || old.cell != cell;
}
