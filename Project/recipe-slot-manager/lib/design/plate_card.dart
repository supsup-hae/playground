import 'package:flutter/material.dart';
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
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.plateHighlight, AppColors.plateShade],
              ),
            ),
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
    final row = Container(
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
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: selected ? AppColors.text : AppColors.textMuted,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              value,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                fontFeatures: [FontFeature.tabularFigures()],
                color: AppColors.text,
              ),
            ),
          ),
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
