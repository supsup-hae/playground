import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/field_editor.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/recipe_pick.dart';

/// 슬롯 화면의 값 묶음. 시안(`design/canvas/SlotsScreen.dc.html`)의 FILM·WHITE BALANCE·TONE.
const slotSections = <(String, List<String>)>[
  (
    'FILM',
    [
      'filmSimulation',
      'monoWarmCool',
      'monoMagentaGreen',
      'dynamicRange',
      'grain',
      'colorChrome',
      'colorChromeFxBlue',
      'smoothSkin',
    ],
  ),
  (
    'TONE',
    ['highlight', 'shadow', 'color', 'sharpness', 'noiseReduction', 'clarity'],
  ),
  (
    'WHITE BALANCE',
    ['whiteBalance', 'colorTemperature', 'wbShiftRed', 'wbShiftBlue'],
  ),
];

/// 카메라 값에서 바뀐 것 하나. 이름이 바뀌면 [field] 가 null 이다.
typedef SlotChange = ({RecipeField? field, String before, String after});

String _shown(RecipeField field, double? value) =>
    value == null ? '—' : field.display(value);

/// 바뀐 값 칩의 글: `GRAIN EFFECT  Strong, Large → Off`, 이름은 `Recipe 5 → Night`.
String changeText(SlotChange change) {
  final label = change.field?.englishLabel.toUpperCase();
  return '${label == null ? '' : '$label  '}${change.before} $_arrow ${change.after}';
}

const _arrow = '→';

/// [camera] 값에서 [values] 로 바뀌는 필드(필드 표 순서). 의미 없는 필드와, 카메라가 받지 않아
/// 쓰지 않는 0 인 모노 WC·MG(`encodeValues`)는 뺀다.
List<SlotChange> fieldChanges(
  Map<String, double> camera,
  Map<String, double> values,
) => [
  for (final field in recipeFields)
    if (values[field.id] case final after?
        when after != camera[field.id] &&
            isApplicable(field, values) &&
            !(field.id.startsWith('mono') && after == 0))
      (
        field: field,
        before: _shown(field, camera[field.id]),
        after: _shown(field, after),
      ),
];

/// What the screen shows for a camera code the app cannot name, so the code
/// can be looked up (docs/unverified.md).
String unknownCodeText(int raw) => '알 수 없는 값 (0x${propLabel(raw)})';

/// `못 읽음 6` on a plate head: how many of its values the camera did not
/// give or the app cannot name (N4). Nothing when all were read.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge(this.count, {super.key});

  final int count;

  /// Values of [ids] with nothing read.
  static int countOf(Iterable<String> ids, Map<String, double> values) =>
      ids.where((id) => values[id] == null).length;

  @override
  Widget build(BuildContext context) => count == 0
      ? const SizedBox.shrink()
      : Text(
          '못 읽음 $count',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.chip,
          ),
        );
}

/// One line under an editor saying its value was not read, shrunk rather
/// than broken mid-word, and the button that reads the camera again.
class UnreadNote extends StatelessWidget {
  const UnreadNote(this.text, {super.key, this.onReread});

  final String text;
  final VoidCallback? onReread;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.sm,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          text,
          maxLines: 1,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ),
      if (onReread case final reread?)
        OutlinedButton.icon(
          onPressed: reread,
          icon: const Icon(AppIcons.arrowsClockwise, size: 16),
          label: const Text('다시 불러오기'),
        ),
    ],
  );
}

/// 값의 필름 이름. 없으면 빈 글.
String filmOf(Map<String, double> values) {
  final film = fieldById['filmSimulation']!;
  final value = values[film.id];
  return value == null ? '' : film.display(value);
}

/// A recipe's values other than the film, as `label value` texts in menu
/// order, the first [take] of them.
List<String> valuesSummary(Map<String, double> values, {int take = 4}) => [
  for (final field in recipeFields)
    if (field.id != 'filmSimulation' && values[field.id] != null)
      '${field.label} ${field.display(values[field.id]!)}',
].take(take).toList();

/// The picked slot's big number (C3), on the camera and set edit screens.
class SlotNumber extends StatelessWidget {
  const SlotNumber(this.slot, {super.key});

  final int slot;

  @override
  Widget build(BuildContext context) {
    return Text(
      'C$slot',
      style: const TextStyle(
        fontFamily: AppType.dialFamily,
        fontSize: 30,
        fontWeight: FontWeight.w700,
        color: AppColors.accent,
      ),
    );
  }
}

/// C1–C7 on the left and the picked slot on the right; narrower than
/// [sideBySideWidth] they stack and turn as one (set edit screen).
class SlotSplit extends StatelessWidget {
  const SlotSplit({
    super.key,
    required this.slots,
    required this.detail,
    this.aside,
  });

  final Widget slots;
  final Widget detail;

  /// Goes under [detail], or beside it from [AppBreakpoints.wide]: then
  /// [detail] keeps [detailWidth] and [aside] takes the rest (decided A2,
  /// 2026-12-03).
  final Widget? aside;

  /// The value plates' width when [aside] sits beside them.
  static const plateWidth = 520.0;

  /// [plateWidth] plus the scroll padding on both sides.
  static const detailWidth = plateWidth + AppSpacing.md * 2;

  /// 슬롯 줄과 고른 슬롯을 나란히 두는 폭.
  static const sideBySideWidth = AppBreakpoints.split;
  static const _edge = EdgeInsets.fromLTRB(
    AppSpacing.lg,
    0,
    AppSpacing.lg,
    AppSpacing.lg,
  );

  @override
  Widget build(BuildContext context) {
    // Room for the save strip floating over the end of the scroll.
    final under = ShutterBar.insetOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final aside = this.aside;
        if (constraints.maxWidth < sideBySideWidth) {
          return ListView(
            padding: _edge.copyWith(bottom: _edge.bottom + under),
            children: [
              slots,
              const SizedBox(height: AppSpacing.lg),
              detail,
              if (aside != null) ...[
                const SizedBox(height: AppSpacing.lg),
                aside,
              ],
            ],
          );
        }
        final scrollPadding = EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md + under,
        );
        final beside =
            aside != null && constraints.maxWidth >= AppBreakpoints.wide;
        // One frame around the slots and the picked slot (Figma 25:2, 27:2).
        return Padding(
          padding: _edge,
          child: FramedSplit(
            side: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: slots,
            ),
            main: beside
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: detailWidth,
                        child: SingleChildScrollView(
                          padding: scrollPadding,
                          child: detail,
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: scrollPadding,
                          child: aside,
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    padding: scrollPadding,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.lg,
                      children: [detail, ?aside],
                    ),
                  ),
          ),
        );
      },
    );
  }
}

/// 슬롯 줄 칸의 레시피 이름과 필름. 이름이 없으면 흐린 비움.
class RecipeNameFilm extends StatelessWidget {
  const RecipeNameFilm({
    super.key,
    required this.name,
    required this.film,
    this.dim = false,
  });

  /// null 이면 빈 슬롯.
  final String? name;
  final String film;

  /// Dims the name like an empty slot (e.g. a photo with no library recipe).
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final empty = name == null || dim;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name ?? '비워 둠',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontWeight: empty ? FontWeight.w500 : FontWeight.w600,
            color: empty ? AppColors.textDim : AppColors.text,
          ),
        ),
        if (film.isNotEmpty)
          Text(
            film,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
      ],
    );
  }
}

/// The picked slot's head: back (phones), the slot number, the recipe menu
/// and save. After a recipe is put in but not yet written, a quiet line
/// names what the camera still holds; which values differ is not listed,
/// since swapping one recipe for another changes most of them.
class SlotHeader extends StatelessWidget {
  const SlotHeader({
    super.key,
    required this.slot,
    required this.name,
    required this.film,
    required this.recipes,
    required this.onLoad,
    required this.onSave,
    required this.menuKey,
    this.onCamera,
    this.back,
    this.onKeep,
    this.keepKey,
  });

  final int slot;
  final String name;

  /// Saves this slot as a library recipe; null rests the button.
  final VoidCallback? onKeep;
  final Key? keepKey;
  final String film;
  final List<Recipe> recipes;
  final ValueChanged<Recipe> onLoad;

  /// 저장할 것이 없거나 카메라가 바쁘면 null.
  final VoidCallback? onSave;
  final Key menuKey;

  /// The name still on the camera while another recipe waits to be saved;
  /// null when nothing was put in.
  final String? onCamera;

  /// Back to the slot list, beside the slot number (phones).
  final Widget? back;

  /// 번호·레시피 메뉴·저장 단추를 한 줄에 두는 최소 폭(글자 배율 1 기준).
  static const _oneLineWidth = 420.0;

  @override
  Widget build(BuildContext context) {
    final save = FilledButton(onPressed: onSave, child: Text('C$slot에 저장'));
    final number = SlotNumber(slot);
    // Under the shell the shutter above the bottom bar saves instead.
    final ownSave = ShutterScope.maybeOf(context) == null;
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final before = onCamera;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Narrow or large text: save drops to its own row.
            final stacked = constraints.maxWidth / scale < _oneLineWidth;
            final top = Row(
              children: [
                if (back case final back?) ...[
                  back,
                  const SizedBox(width: AppSpacing.md),
                ],
                number,
                const SizedBox(width: AppSpacing.md),
                Expanded(child: _recipeMenu(context)),
                if (keepKey != null) ...[
                  const SizedBox(width: AppSpacing.xs),
                  AppIconButton(
                    key: keepKey,
                    label: '레시피로 저장',
                    onPressed: onKeep,
                    icon: const MotionIcon(AppIcons.bookmarkSimple),
                  ),
                ],
                if (!stacked && ownSave) ...[
                  const SizedBox(width: AppSpacing.md),
                  save,
                ],
              ],
            );
            if (!stacked || !ownSave) return top;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                top,
                const SizedBox(height: AppSpacing.sm),
                save,
              ],
            );
          },
        ),
        if (before != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            '현재 카메라 설정: ${before.isEmpty ? '이름 없는 설정' : before}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ],
    );
  }

  Widget _recipeMenu(BuildContext context) => RecipePick(
    key: menuKey,
    name: name,
    film: film,
    recipes: recipes,
    currentId: recipes.where((r) => r.name == name).firstOrNull?.id,
    pending: onCamera != null,
    tooltip: '레시피로 바꾸기',
    onPicked: (recipe) {
      if (recipe != null) onLoad(recipe);
    },
  );
}

/// Silver pill naming one changed value (`HIGHLIGHT −1 → +0.5`).
class ChangeChip extends StatelessWidget {
  const ChangeChip({super.key, required this.text, this.onTap});

  final String text;

  /// Null for a chip that only shows a change: it is then not a button.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = DefaultTextStyle.of(context).style.fontFamily;
    // The chip shows 30 tall; the tap area is the full control height.
    return Semantics(
      button: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 40),
          ),
          alignment: Alignment.center,
          child: Container(
            constraints: const BoxConstraints(minHeight: 30),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: const ShapeDecoration(
              color: AppColors.plate,
              shape: StadiumBorder(),
            ),
            // Barlow has no arrow, so it is drawn in the body font.
            child: Text.rich(
              TextSpan(
                children: [
                  for (final (i, part) in text.split(' $_arrow ').indexed) ...[
                    if (i > 0)
                      TextSpan(
                        text: ' $_arrow ',
                        style: TextStyle(fontFamily: body, fontSize: 14),
                      ),
                    TextSpan(text: part),
                  ],
                ],
              ),
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.plateText,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 값 묶음 카드 하나. 실버 판 머리 아래에 값 줄이 있고, 고른 줄의 편집기가 옆(넓으면) 또는
/// 아래에 붙는다. 카메라와 달라진 값은 실버 바탕, 고른 줄은 빨간빛 바탕과 왼쪽 빨간 막대다.
class SlotSection extends StatelessWidget {
  const SlotSection({
    super.key,
    required this.title,
    required this.fields,
    required this.values,
    required this.camera,
    required this.picked,
    required this.onPick,
    required this.onChanged,
    required this.rowKey,
    this.rowsWidth = 280,
    this.unsetText = '카메라 값을 읽지 못했습니다',
    this.onClear,
    this.unknown = const {},
    this.rowHeight,
    this.fill = false,
    this.onReread,
  });

  /// Reads the camera again, offered under a value that was not read.
  final VoidCallback? onReread;

  /// Height of a value row; null is the usual 40 (taller on phones). A
  /// recipe editor fitted to the window sets it between 32 and 40.
  final double? rowHeight;

  /// Laid out at a height it is given (a fitted editor): the rows scroll
  /// inside the card when they do not all fit, and the editor keeps its
  /// place beside them.
  final bool fill;

  /// Raw codes the camera holds that the app cannot name, by field id.
  final Map<String, int> unknown;

  /// Shown in the editor when the picked field has no value.
  final String unsetText;

  /// Clears a value back to "keep the camera's" (recipes). Null hides it.
  final ValueChanged<RecipeField>? onClear;

  /// Plate rows use the Figma's shorter names where the full one is cut off.

  /// Narrowest editor beside the rows; narrower cards put it under them.
  static const editorMinWidth = 180.0;

  /// Width of the value rows when the editor sits beside them.
  final double rowsWidth;

  final String title;
  final List<RecipeField> fields;

  /// 쓸 값(카메라 값에 바꾼 값을 덮은 것)과 카메라 값.
  final Map<String, double> values;
  final Map<String, double> camera;
  final String picked;
  final ValueChanged<String> onPick;
  final void Function(RecipeField field, double value) onChanged;
  final Key Function(String fieldId) rowKey;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, outer) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: AppDecor.panel,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 32,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  decoration: const BoxDecoration(gradient: AppDecor.plate),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontFamily: AppType.dialFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: AppColors.plateText,
                          ),
                        ),
                      ),
                      // A recipe's blank keeps the camera's value; only a
                      // slot's blank is a value that was not read.
                      if (onClear == null)
                        UnreadBadge(
                          UnreadBadge.countOf(fields.map((f) => f.id), values),
                        ),
                    ],
                  ),
                ),
                _filling(
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // Narrow cards open the editor right under the picked row.
                      if (constraints.maxWidth < rowsWidth + editorMinWidth) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final field in fields)
                              _Unfolding(
                                row: _row(context, field, narrow: true),
                                closeSlowly:
                                    fields.indexWhere((f) => f.id == picked) <
                                    fields.indexOf(field),
                                editor: field.id != picked
                                    ? null
                                    : DecoratedBox(
                                        key: _openEditorKey,
                                        decoration: const BoxDecoration(
                                          color: AppColors.background,
                                          border: Border(
                                            top: BorderSide(
                                              color: AppColors.divider,
                                            ),
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(
                                            AppSpacing.md,
                                          ),
                                          child: _editor(narrow: true),
                                        ),
                                      ),
                              ),
                          ],
                        );
                      }
                      final rows = Column(
                        children: [
                          for (final field in fields) _row(context, field),
                        ],
                      );
                      final editor = Padding(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        child: _editor(),
                      );
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: rowsWidth,
                            child: fill
                                ? SingleChildScrollView(child: rows)
                                : rows,
                          ),
                          Expanded(
                            child: DecoratedBox(
                              decoration: const BoxDecoration(
                                border: Border(
                                  left: BorderSide(color: AppColors.divider),
                                ),
                              ),
                              child: editor,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
            // Made taller than its content (beside WHITE BALANCE), the line
            // between the rows and the editor runs on to the foot of the card.
            if (outer.minHeight > 0 &&
                outer.maxWidth >= rowsWidth + editorMinWidth)
              Positioned(
                top: 32,
                bottom: 0,
                left: rowsWidth,
                width: 1,
                child: const ColoredBox(color: AppColors.divider),
              ),
          ],
        ),
      ),
    );
  }

  static const _openEditorKey = ValueKey('open-editor');

  /// With [fill] the rows and the editor take the card's height.
  Widget _filling(Widget child) => fill ? Expanded(child: child) : child;

  /// Narrow cards: the editor open above [tapped] closes at once, which
  /// would pull the tapped row up by its height. Scrolling back by as much
  /// in the same frame keeps the row where the finger is.
  void _holdRow(BuildContext context, RecipeField tapped) {
    final open = fields.indexWhere((f) => f.id == picked);
    if (open < 0 || open >= fields.indexOf(tapped)) return;
    var height = 0.0;
    void visit(Element element) {
      if (element.widget.key == _openEditorKey) {
        height = element.size?.height ?? 0;
      } else {
        element.visitChildren(visit);
      }
    }

    (context as Element).visitChildren(visit);
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || height == 0) return;
    position.jumpTo(
      math.max(position.minScrollExtent, position.pixels - height),
    );
  }

  Widget _row(BuildContext context, RecipeField field, {bool narrow = false}) {
    final on = field.id == picked;
    final value = values[field.id];
    final changed = value != null && value != camera[field.id];
    final Color fill;
    if (changed) {
      fill = AppColors.plate;
    } else if (on) {
      fill = AppColors.selectedTint;
    } else {
      fill = Colors.transparent;
    }
    final Color labelColor;
    if (changed) {
      labelColor = AppColors.plateMuted;
    } else if (on) {
      labelColor = AppColors.text;
    } else {
      labelColor = AppColors.textMuted;
    }
    return Semantics(
      selected: on,
      label: changed ? '카메라와 다름' : null,
      child: InkWell(
        key: rowKey(field.id),
        onTap: () {
          if (narrow) _holdRow(context, field);
          onPick(field.id);
        },
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fade),
          curve: AppMotion.ease,
          constraints: BoxConstraints(
            minHeight: rowHeight ?? AppBreakpoints.tapHeight(context, 40),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: fill,
            border: Border(
              left: BorderSide(
                color: on ? AppColors.accent : Colors.transparent,
                width: 4,
              ),
              top: const BorderSide(color: AppColors.divider),
            ),
          ),
          child: Row(
            // Both may shrink, so a long label never pushes the value away;
            // a short one leaves the value at the right edge as in Figma.
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // The official names are long (COLOR CHROME FX BLUE): the name
              // gets the larger share and shrinks rather than being cut.
              Flexible(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    field.englishLabel.toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppType.dialFamily,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: labelColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                flex: 2,
                child: PlateValueText(
                  value == null && unknown.containsKey(field.id)
                      ? '?'
                      : _shown(field, value),
                  color: changed ? AppColors.plateText : AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The picked field's editor. It is there for a blank value too, so
  /// picking a row is enough to start choosing. [narrow] is the editor
  /// opened under its row: the value left of the dial.
  Widget _editor({bool narrow = false}) {
    final field = fieldById[picked];
    if (field == null) return const SizedBox.shrink();
    final value = values[field.id];
    final clear = onClear;
    // A recipe's blank keeps the camera's value and needs no words; a
    // slot's blank is a value that could not be read or named.
    final note = value != null
        ? null
        : switch (unknown[field.id]) {
            final raw? => unknownCodeText(raw),
            null => clear == null ? unsetText : null,
          };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Align(
          alignment: Alignment.topCenter,
          // Dimmed while it holds nothing read; picking a value still works.
          child: Opacity(
            opacity: note == null ? 1 : _unreadOpacity,
            child: FieldValueEditor(
              key: ValueKey('editor-${field.id}'),
              field: field,
              value: value,
              resetValue: camera[field.id],
              showLabel: false,
              beside: narrow,
              onChanged: (v) => onChanged(field, v),
              // Tapping the picked value again keeps the camera's.
              onCleared: clear == null || value == null
                  ? null
                  : () => clear(field),
            ),
          ),
        ),
        if (note != null) UnreadNote(note, onReread: onReread),
      ],
    );
  }

  static const _unreadOpacity = 0.35;
}

/// A value row with its editor under it. The editor folds open; the one it
/// replaces is gone at once, so only what is below the picked row moves.
class _Unfolding extends StatefulWidget {
  const _Unfolding({
    required this.row,
    required this.editor,
    this.closeSlowly = false,
  });

  final Widget row;

  /// Null while another row is picked.
  final Widget? editor;

  /// The row picked next is above this one: fold the editor away instead of
  /// dropping it, so the end of a scrolled list does not jump.
  final bool closeSlowly;

  @override
  State<_Unfolding> createState() => _UnfoldingState();
}

class _UnfoldingState extends State<_Unfolding>
    with SingleTickerProviderStateMixin {
  late final _open = AnimationController(
    vsync: this,
    value: widget.editor == null ? 0 : 1,
  )..addListener(_reveal);
  late final _eased = CurvedAnimation(parent: _open, curve: AppMotion.ease);

  /// The editor on show, kept while it folds away.
  late Widget? _shown = widget.editor;

  @override
  void didUpdateWidget(_Unfolding old) {
    super.didUpdateWidget(old);
    final move = AppMotion.of(context, AppMotion.move);
    if (widget.editor case final editor?) {
      _shown = editor;
      if (old.editor == null) {
        _open
          ..duration = move
          ..forward(from: 0);
      }
    } else if (old.editor != null) {
      if (widget.closeSlowly && move > Duration.zero) {
        _open
          ..duration = move
          ..reverse().whenComplete(() {
            if (mounted && widget.editor == null) setState(() => _shown = null);
          });
      } else {
        _open.value = 0;
        _shown = null;
      }
    }
  }

  /// While the editor unfolds, scrolls only as far as needed to keep the row
  /// and its editor on screen above the shutter band.
  void _reveal() {
    if (_open.status != AnimationStatus.forward) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      final view = Scrollable.maybeOf(context)?.position.viewportDimension;
      if (box is! RenderBox || !box.hasSize || view == null) return;
      final height = box.size.height + ShutterBar.insetOf(context);
      box.showOnScreen(
        rect: Offset.zero & Size(box.size.width, math.min(height, view)),
      );
    });
  }

  @override
  void dispose() {
    _eased.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.row,
        if (_shown case final editor?)
          SizeTransition(
            sizeFactor: _eased,
            alignment: Alignment.topCenter,
            child: FadeTransition(
              opacity: _eased,
              child: IgnorePointer(
                ignoring: widget.editor == null,
                child: editor,
              ),
            ),
          ),
      ],
    );
  }
}

/// One set value: its engraved name, then the value.
class ValueChip extends StatelessWidget {
  const ValueChip({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.line),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label  ',
              style: const TextStyle(
                fontSize: 12,
                letterSpacing: 0.4,
                color: AppColors.textMuted,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
        style: const TextStyle(
          fontFamily: AppType.dialFamily,
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
    );
  }
}

/// The few values a slot card shows so slots can be told apart without
/// opening them: dynamic range, highlight, shadow, grain and white balance
/// (camera-screen plan B). Values that do not apply are left out.
List<(String, String)> slotHighlights(Map<String, double> values) {
  String? shown(String id) {
    final field = fieldById[id]!;
    final value = values[id];
    if (value == null || !isApplicable(field, values)) return null;
    return field.display(value);
  }

  final wb = values['whiteBalance'] == wbColorTemperature.toDouble()
      ? shown('colorTemperature')
      : shown('whiteBalance');
  return [
    if (shown('dynamicRange') case final dr?) ('DR', dr.replaceFirst('DR', '')),
    if (shown('highlight') case final h?) ('H', h),
    if (shown('shadow') case final s?) ('S', s),
    if (shown('grain') case final g?) ('GRAIN', g),
    ?(wb == null ? null : ('WB', wb)),
  ];
}
