import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion/feedback.dart';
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

/// An empty screen (R3): the screen's own thing struck through in red
/// ("none") in a sunken tile, what is missing, and the one thing to do about
/// it, centred. Use [EmptyArea] to centre it in the space left on screen.
class EmptyState extends StatelessWidget {
  const EmptyState(this.label, {super.key, required this.icon, this.action});

  final String label;
  final IconData icon;

  /// The one thing to do about it, under the label.
  final Widget? action;

  static const tileSize = 56.0;

  /// Shown the first time: the tile, the words and the action come into
  /// focus one after another (Reveal with blur), once.
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.md,
    children: [
      for (final (i, part) in _parts.indexed)
        Reveal(index: i, blur: true, child: part),
    ],
  );

  List<Widget> get _parts => [
    ExcludeSemantics(
      child: Container(
        width: tileSize,
        height: tileSize,
        decoration: BoxDecoration(
          color: AppColors.recess,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: AppColors.line),
        ),
        child: CustomPaint(
          foregroundPainter: const NoneSlash(),
          child: Icon(icon, size: 24, color: AppColors.textMuted),
        ),
      ),
    ),
    Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AppColors.text,
      ),
    ),
    ?action,
  ];
}

/// A load that failed (shared parts 2): a warning icon, one line saying
/// what failed, and the one thing to try again, in a row that wraps. The
/// same everywhere a list, a folder or the camera could not be read; a
/// screen that is merely empty uses [EmptyState] instead.
class ErrorLine extends StatelessWidget {
  const ErrorLine(
    this.text, {
    super.key,
    this.onRetry,
    this.retryLabel = '다시 시도',
  });

  final String text;
  final VoidCallback? onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    children: [
      const Icon(AppIcons.warningCircle, size: 18, color: AppColors.danger),
      Text(text, style: const TextStyle(color: AppColors.text)),
      if (onRetry case final retry?)
        TextButton.icon(
          onPressed: retry,
          icon: const Icon(AppIcons.arrowsClockwise, size: 16),
          label: Text(retryLabel),
        ),
    ],
  );
}

/// The red stroke across an empty screen's icon.
class NoneSlash extends CustomPainter {
  const NoneSlash();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const half = 13.0;
    canvas.drawLine(
      c + const Offset(-half, half),
      c + const Offset(half, -half),
      Paint()
        ..color = AppColors.accent
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(NoneSlash old) => false;
}

/// Centres [child] (an [EmptyState]) in the room it is given, and scrolls
/// when that room is shorter than the child (a phone held sideways).
class EmptyArea extends StatelessWidget {
  const EmptyArea({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: math.max(0, constraints.maxWidth - AppSpacing.lg * 2),
          minHeight: constraints.hasBoundedHeight
              ? math.max(0, constraints.maxHeight - AppSpacing.lg * 2)
              : 0,
        ),
        child: Center(child: child),
      ),
    ),
  );
}
