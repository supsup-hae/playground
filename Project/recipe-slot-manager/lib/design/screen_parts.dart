import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion/screen_turn.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// On wide windows the camera bar shares one row with the tab's head
/// (decided A1-1, 2026-12-03): the bar keeps its two ends over the body and
/// the head sits between them. [left] and [right] are how much of the body's
/// top row those ends cover.
class BarInset extends InheritedWidget {
  const BarInset({
    super.key,
    required this.on,
    required this.left,
    required this.right,
    required super.child,
  });

  /// Whether the heads share the bar's row. The shell keeps this widget in
  /// place either way, so the tabs below keep their state when the window
  /// crosses the width where the row is shared.
  final bool on;
  final double left;
  final double right;

  /// The shared row's height; a line runs under it.
  static const rowHeight = 56.0;

  /// The inset while the row is shared; null otherwise.
  static BarInset? maybeOf(BuildContext context) {
    final inset = context.dependOnInheritedWidgetOfExactType<BarInset>();
    return inset != null && inset.on ? inset : null;
  }

  @override
  bool updateShouldNotify(BarInset old) =>
      old.on != on || old.left != left || old.right != right;
}

/// A tab's head: the title in a band as tall as an icon button, actions at
/// its right, an optional quiet line under it. Every tab uses it, so the
/// title sits at the same height on each; it stays put while the tab turns.
class TabHead extends StatelessWidget {
  const TabHead({
    super.key,
    required this.title,
    this.trailing = const [],
    this.subtitle,
    this.padding,
  });

  /// Usually `Text(…, style: AppType.screenTitle)`.
  final Widget title;
  final List<Widget> trailing;
  final String? subtitle;

  /// By default [padOf].
  final EdgeInsets? padding;

  /// Around a head that starts a page.
  static const pagePadding = EdgeInsets.fromLTRB(
    AppSpacing.lg,
    AppSpacing.lg,
    AppSpacing.lg,
    AppSpacing.md,
  );

  /// Around a head that starts a tab: [pagePadding], or within the camera
  /// bar's row when the bar shares it ([BarInset]), the band centred in it.
  static EdgeInsets padOf(BuildContext context) {
    final inset = BarInset.maybeOf(context);
    if (inset == null) return pagePadding;
    final top =
        (BarInset.rowHeight - AppBreakpoints.iconTap(context).height) / 2;
    return EdgeInsets.fromLTRB(
      inset.left,
      top,
      inset.right,
      AppSpacing.md + top,
    );
  }

  /// [title] centred in a band as tall as the actions beside it, for heads
  /// laid out by hand (a wrapping row, a search field beside the title).
  static Widget band(BuildContext context, Widget title) => SizedBox(
    height: AppBreakpoints.iconTap(context).height,
    child: Align(alignment: Alignment.centerLeft, child: title),
  );

  @override
  Widget build(BuildContext context) {
    const quiet = TextStyle(fontSize: 12, color: AppColors.textMuted);
    // In the camera bar's row the quiet line follows the title on its row.
    final inline = BarInset.maybeOf(context) != null;
    final heading = switch ((subtitle, inline)) {
      (final subtitle?, true) => Row(
        spacing: AppSpacing.md,
        children: [
          title,
          Flexible(
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: quiet,
            ),
          ),
        ],
      ),
      _ => title,
    };
    return StillChrome(
      child: Padding(
        padding: padding ?? padOf(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.xs,
              children: [
                Expanded(child: band(context, heading)),
                ...trailing,
              ],
            ),
            if (subtitle case final subtitle? when !inline)
              Text(subtitle, style: quiet),
          ],
        ),
      ),
    );
  }
}

/// A screen title (Figma "Screen Title") over [child], which takes the rest
/// of the height.
class TitledScreen extends StatelessWidget {
  const TitledScreen({
    super.key,
    required this.title,
    required this.child,
    this.trailing = const [],
    this.subtitle,
  });

  final String title;
  final Widget child;

  /// A quiet line under the title (the camera model on the camera tab).
  final String? subtitle;

  /// Screen-wide actions at the right of the title.
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHead(
          title: Text(title, style: AppType.screenTitle),
          subtitle: subtitle,
          trailing: trailing,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: child,
          ),
        ),
      ],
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
    this.titleWidget,
  });

  final String title;

  /// Drawn in place of [title] when the title needs its own look (the photo
  /// detail's file name in the dial face, rolling as the photo changes).
  final Widget? titleWidget;

  /// Where back goes, read out on the [BackTile].
  final String backLabel;

  /// Widgets after the title, laid out in a [Row] (they may use [Expanded]).
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final back = [
      if (Navigator.of(context).canPop()) BackTile(label: backLabel),
    ];
    final text =
        titleWidget ??
        Text(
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

/// Back, the same square everywhere (`ButtonsScreen` A, Figma 141:2536): a
/// framed arrow, 40 square (44 on phones). [label] names where it goes
/// ("레시피 목록으로") for screen readers and the mouse; it is not drawn.
/// While pressed the arrow steps 3px left, then springs back. Without
/// [onPressed] it pops the route.
/// [BackTile] as an [AppBar]'s leading, 16 from the edge like the one in
/// [ScreenHeader] (the theme's `leadingWidth` leaves room for it).
class AppBarBack extends StatelessWidget {
  const AppBarBack({super.key, this.label = '이전 화면으로'});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.lg),
    child: Align(
      alignment: Alignment.centerLeft,
      child: BackTile(label: label),
    ),
  );
}

class BackTile extends StatefulWidget {
  const BackTile({super.key, this.label = '이전 화면으로', this.onPressed});

  final String label;
  final VoidCallback? onPressed;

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
    return Listener(
      onPointerDown: (_) => _press(true),
      onPointerUp: (_) => _press(false),
      onPointerCancel: (_) => _press(false),
      child: AppIconButton(
        look: IconButtonLook.outline,
        label: widget.label,
        onPressed: widget.onPressed ?? () => Navigator.of(context).maybePop(),
        icon: AnimatedSlide(
          offset: Offset(_down ? -BackTile.nudge / 18 : 0, 0),
          duration: AppMotion.of(
            context,
            _down ? AppMotion.press : AppMotion.release,
          ),
          curve: AppMotion.ease,
          child: const Icon(AppIcons.arrowLeft, size: 18),
        ),
      ),
    );
  }
}

/// Keeps [child] at most [AppBreakpoints.maxBody] wide, centred on the
/// home colour. The narrower size is handed down in [MediaQuery] too, so
/// screens that lay out by window width see the width they really get.
///
/// The widget tree is the same at every width: switching it when the window
/// crossed the cap would rebuild [child] and every screen in it, losing
/// their state (picked photo, edits not saved yet).
class MaxBodyWidth extends StatelessWidget {
  const MaxBodyWidth({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = math.min(size.width, AppBreakpoints.maxBody);
    final side = (size.width - width) / 2;
    return ColoredBox(
      // Only the sides show it; below the cap nothing is painted.
      color: side > 0 ? AppColors.background : Colors.transparent,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: side),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(size: Size(width, size.height)),
          child: child,
        ),
      ),
    );
  }
}

/// The buttons of a card, window or dialog (button-layout.plan.md): at the
/// right end at their own width, in the order given ([secondary] ...
/// [primary] last), [sm] apart, wrapping to a second line when narrow. A
/// dangerous action goes in [danger], away at the left end of the line.
class ActionRow extends StatelessWidget {
  const ActionRow({super.key, required this.children, this.danger});

  /// Secondary actions first, the one primary action last.
  final List<Widget> children;

  /// Kept apart from the others at the left end, such as delete.
  final Widget? danger;

  @override
  Widget build(BuildContext context) {
    final actions = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: children,
    );
    final danger = this.danger;
    if (danger == null) {
      return Align(alignment: Alignment.centerRight, child: actions);
    }
    return Row(
      spacing: AppSpacing.md,
      children: [
        danger,
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: actions),
        ),
      ],
    );
  }
}
