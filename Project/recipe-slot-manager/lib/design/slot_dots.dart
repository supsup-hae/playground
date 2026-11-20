import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// C1–C7 in a dark groove: lit dots for slots that held a recipe.
class SlotDots extends StatelessWidget {
  const SlotDots(this.filled, {super.key});

  final List<bool> filled;

  @override
  Widget build(BuildContext context) {
    final count = filled.where((f) => f).length;
    return Semantics(
      label: '슬롯 $count개',
      excludeSemantics: true,
      child: Container(
        height: 12,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        decoration: const BoxDecoration(
          color: AppColors.recess,
          borderRadius: BorderRadius.all(Radius.circular(AppRadius.pill)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            for (final on in filled)
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? AppColors.accent : AppColors.lineStrong,
                ),
                child: const SizedBox.square(dimension: 4),
              ),
          ],
        ),
      ),
    );
  }
}

/// An empty list: an unlit C1–C7 groove and a short name for what is missing
/// (`design/canvas/SystemScreens.dc.html` EMPTY).
class EmptyState extends StatelessWidget {
  const EmptyState(this.label, {super.key, this.action});

  final String label;

  /// The one thing to do about it, under the label.
  final Widget? action;

  // On the content's left edge from the top, not floated in the middle
  // (button-layout.plan.md).
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.md,
    children: [
      ExcludeSemantics(child: SlotDots(List.filled(7, false))),
      Text(label, style: AppType.label),
      ?action,
    ],
  );
}
