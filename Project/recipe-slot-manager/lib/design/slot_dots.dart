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

/// An empty list: what is missing under a sunken icon tile, and the one
/// thing to do about it. On the content's left edge from the top, not
/// floated in the middle (button-layout.plan.md).
class EmptyState extends StatelessWidget {
  const EmptyState(this.label, {super.key, required this.icon, this.action});

  final String label;
  final IconData icon;

  /// The one thing to do about it, under the label.
  final Widget? action;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.md,
    children: [
      ExcludeSemantics(
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.recess,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.line),
          ),
          child: Icon(icon, size: 24, color: AppColors.textMuted),
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.text,
        ),
      ),
      ?action,
    ],
  );
}
