import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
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
  const ScreenHeader(
    this.title, {
    super.key,
    this.trailing = const [],
    this.backLabel = '이전 화면으로',
  });

  final String title;

  /// Where back goes, read out on the [BackTile].
  final String backLabel;

  /// Widgets after the title, laid out in a [Row] (they may use [Expanded]).
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final back = [
      if (Navigator.of(context).canPop()) BackTile(label: backLabel),
    ];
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

/// [back] then [title] on one row, the title cut short when it runs long
/// (Figma "제목 줄").
class TitleRow extends StatelessWidget {
  const TitleRow({super.key, required this.title, required this.back});

  final String title;
  final Widget back;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.md,
      children: [
        back,
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.screenTitle,
          ),
        ),
      ],
    );
  }
}

/// Back, the same square everywhere (`ButtonsScreen` A, Figma 141:2536): a
/// framed arrow, 40 square (44 on phones). [label] names where it goes
/// ("레시피 목록으로") for screen readers and the mouse; it is not drawn.
/// While pressed the arrow steps 3px left, then springs back. Without
/// [onPressed] it pops the route.
class BackTile extends StatefulWidget {
  const BackTile({super.key, this.label = '이전 화면으로', this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  static const side = 40.0;
  static const nudge = 3.0;

  @override
  State<BackTile> createState() => _BackTileState();
}

class _BackTileState extends State<BackTile> {
  var _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    final side = AppBreakpoints.tapHeight(context, BackTile.side);
    return Listener(
      onPointerDown: (_) => _press(true),
      onPointerUp: (_) => _press(false),
      onPointerCancel: (_) => _press(false),
      child: IconButton.outlined(
        tooltip: widget.label,
        onPressed: widget.onPressed ?? () => Navigator.of(context).maybePop(),
        style:
            IconButton.styleFrom(
              fixedSize: Size.square(side),
              minimumSize: Size.square(side),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              foregroundColor: AppColors.text,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ).copyWith(
              side: const WidgetStatePropertyAll(
                BorderSide(color: AppColors.line),
              ),
            ),
        icon: AnimatedSlide(
          offset: Offset(_down ? -BackTile.nudge / 18 : 0, 0),
          duration: AppMotion.of(context, AppMotion.press),
          curve: _down ? AppMotion.ease : AppMotion.spring,
          child: const Icon(AppIcons.arrowLeft, size: 18),
        ),
      ),
    );
  }
}
