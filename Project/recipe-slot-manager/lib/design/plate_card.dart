import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 실버 판 머리가 달린 값 묶음 카드. 머리 왼쪽에 [title](FILM 같은 묶음 이름), 오른쪽에 [trailing].
class PlateCard extends StatelessWidget {
  const PlateCard({
    super.key,
    required this.title,
    this.trailing,
    required this.child,
    this.fill = false,
  });

  final String title;

  final Widget? trailing;
  final Widget child;

  /// When true, [child] takes the height left under the head.
  final bool fill;

  /// The silver head's height; a [IconButtonLook.plate] button fits in it.
  static const headHeight = 32.0;

  static const titleStyle = TextStyle(
    fontFamily: AppType.dialFamily,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
    color: AppColors.plateText,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: AppDecor.panel,
      child: Column(
        // As tall as its content unless told to fill: in a popup the room
        // given is the whole screen, and the card stretched to it.
        mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: headHeight),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: const BoxDecoration(gradient: AppDecor.plate),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: titleStyle,
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          if (fill) Expanded(child: child) else child,
        ],
      ),
    );
  }
}

/// One read-only row of a value group: the value's name (English capitals)
/// and the value. With [onTap] the row can be picked; [selected] paints it.
class PlateValueRow extends StatelessWidget {
  const PlateValueRow({
    super.key,
    required this.label,
    required this.value,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final String value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = AnimatedContainer(
      duration: AppMotion.of(context, AppMotion.fade),
      curve: AppMotion.ease,
      constraints: BoxConstraints(
        minHeight: onTap == null ? 36 : AppBreakpoints.tapHeight(context, 36),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: selected ? AppColors.selectedTint : null,
        border: Border(
          top: const BorderSide(color: AppColors.divider),
          left: selected
              ? const BorderSide(color: AppColors.accent, width: 4)
              : BorderSide.none,
        ),
      ),
      // Value at the right edge (Figma 27:2); either side may shrink.
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Long official names shrink rather than being cut.
          Flexible(
            flex: 3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppType.dialFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: selected ? AppColors.text : AppColors.textMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(flex: 2, child: PlateValueText(value)),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

/// A picked row: red tint and a 4px red bar on the left (decision A2).
BoxDecoration pickedRow({required bool on}) => BoxDecoration(
  color: on ? AppColors.selectedTint : null,
  borderRadius: BorderRadius.circular(AppRadius.md),
  border: on
      ? const Border(left: BorderSide(color: AppColors.accent, width: 4))
      : null,
);

/// A plate row's value in dial type, right-aligned. Long names (ETERNA
/// BLEACH BYPASS) shrink to fit instead of being cut off.
class PlateValueText extends StatelessWidget {
  const PlateValueText(this.value, {super.key, this.color = AppColors.text});

  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return RollSwitcher(
      child: FittedBox(
        key: ValueKey(value),
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerRight,
        child: Text(
          value,
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppType.dialFamily,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
            color: color,
          ),
        ),
      ),
    );
  }
}
