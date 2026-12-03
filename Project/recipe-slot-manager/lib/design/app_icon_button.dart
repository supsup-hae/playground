import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// How an [AppIconButton] sits on what is under it.
enum IconButtonLook {
  /// No frame: screen and item actions (Figma `Icon Button` Style=Ghost).
  ghost,

  /// A thin frame: the one screen-wide "new" action, back, steps
  /// (Style=Outline).
  outline,

  /// On a silver plate's head: dark glyph, no frame.
  plate,

  /// Over a photo: a round, see-through dark disc.
  photo,

  /// Silver fill: closing a full-screen view.
  solid,
}

/// The app's one icon button (Figma `Icon Button`, node 144:2619): 40 square
/// on large windows and 44 on phones, an icon instead of a word, and [label]
/// read out and shown on hover in place of the word. [count] rides on the
/// icon as a badge. Every icon-only action in the app goes through this, so
/// its size, frame and badge change in one place.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    this.onPressed,
    this.look = IconButtonLook.ghost,
    this.count,
    this.accentBadge = false,
    this.color,
  });

  /// Usually a [MotionIcon]; [StateIcon] and [BackTile] pass moving ones.
  final Widget icon;
  final String label;
  final VoidCallback? onPressed;
  final IconButtonLook look;

  /// Shown as a badge when above zero.
  final int? count;

  /// The badge in the accent colour (a filter that is on) rather than grey
  /// (a plain count).
  final bool accentBadge;

  /// Keeps this colour enabled or not: a state icon's colour is its state.
  final Color? color;

  /// The button style for [look]; a [PopupMenuButton] that opens from an
  /// icon uses it too.
  static ButtonStyle styleOf(
    BuildContext context, {
    IconButtonLook look = IconButtonLook.ghost,
    Color? color,
  }) {
    // On a plate's head the button keeps the head's height, and its glyph
    // ends on the head's right padding like a title would.
    final plate = look == IconButtonLook.plate;
    final tap = AppBreakpoints.iconTap(context);
    final side = plate ? Size(tap.width, PlateCard.headHeight) : tap;
    final shape = look == IconButtonLook.photo
        ? const CircleBorder()
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          );
    final foreground =
        color ??
        switch (look) {
          IconButtonLook.plate || IconButtonLook.solid => AppColors.plateText,
          _ => AppColors.text,
        };
    final background = switch (look) {
      IconButtonLook.photo => AppColors.background.withValues(alpha: 0.7),
      IconButtonLook.solid => AppColors.plate,
      _ => null,
    };
    return IconButton.styleFrom(
      fixedSize: side,
      minimumSize: side,
      padding: EdgeInsets.zero,
      alignment: plate ? Alignment.centerRight : null,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: shape,
      foregroundColor: foreground,
      backgroundColor: background,
      side: look == IconButtonLook.outline
          ? const BorderSide(color: AppColors.line)
          : null,
    ).copyWith(
      // Under a mouse the glyph (and a solid or photo disc) brightens
      // instead of a veil, like every other button.
      foregroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? (color ?? foreground.withValues(alpha: 0.38))
            : states.contains(WidgetState.hovered)
            ? hoverBright(foreground)
            : foreground,
      ),
      backgroundColor: background == null
          ? null
          : WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.hovered)
                  ? hoverBright(background)
                  : background,
            ),
      overlayColor: noHoverVeil,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    return IconButton(
      tooltip: label,
      onPressed: onPressed,
      style: styleOf(context, look: look, color: color),
      icon: count == null || count <= 0
          ? icon
          : Badge.count(
              count: count,
              backgroundColor: accentBadge
                  ? AppColors.accent
                  : AppColors.surfaceRaised,
              textColor: accentBadge ? AppColors.onChip : AppColors.text,
              child: icon,
            ),
    );
  }
}
