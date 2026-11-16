import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// A screen title (Figma "Screen Title") over [child], which takes the rest
/// of the height.
class TitledScreen extends StatelessWidget {
  const TitledScreen({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Text(title, style: AppType.screenTitle),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// A page's head: back (when there is a page to go back to), the title, then
/// [trailing] on the same row (Figma 25:2, 27:2, 29:2). On phones [trailing]
/// moves to a row of its own so neither gets squeezed.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader(this.title, {super.key, this.trailing = const []});

  final String title;

  /// Widgets after the title, laid out in a [Row] (they may use [Expanded]).
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final back = [if (Navigator.of(context).canPop()) const BackButton()];
    final text = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppType.screenTitle,
    );
    // Wide: the title keeps its width so [trailing] (often Expanded) gets the
    // rest and ends at the right edge.
    if (!AppBreakpoints.isCompact(context)) {
      return Row(
        spacing: AppSpacing.md,
        children: [...back, text, ...trailing],
      );
    }
    final head = [...back, Flexible(child: text)];
    if (trailing.isEmpty) return Row(spacing: AppSpacing.md, children: head);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Row(spacing: AppSpacing.md, children: head),
        Row(spacing: AppSpacing.md, children: trailing),
      ],
    );
  }
}

/// A list beside what is picked in it, in one frame (Figma 23:2, 25:2, 27:2,
/// 28:2).
class FramedSplit extends StatelessWidget {
  const FramedSplit({
    super.key,
    required this.side,
    required this.main,
    this.sideWidth = defaultSideWidth,
  });

  static const defaultSideWidth = 300.0;

  final Widget side;
  final Widget main;
  final double sideWidth;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: AppDecor.panel,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(width: sideWidth, child: side),
          const VerticalDivider(width: 1),
          Expanded(child: main),
        ],
      ),
    );
  }
}

/// "← [label]": goes back from an editor to its list on phones (Figma
/// 98:55530, 98:56954).
class ListBackButton extends StatelessWidget {
  const ListBackButton(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton(
        onPressed: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [const Text('←'), Text(label)],
        ),
      ),
    );
  }
}
