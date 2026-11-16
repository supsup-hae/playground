import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// How an icon moves once when its button is pressed.
enum IconMotion {
  /// One full turn (read again, sync).
  spin,

  /// A short shake side to side (delete).
  wiggle,

  /// Pulls in and lets go, like a shutter (camera, close).
  squeeze,

  /// Dips down and comes back (bring in).
  drop,

  /// A quarter turn (add).
  quarterTurn,

  /// A small jump (sets, folders, tabs).
  hop,
}

/// Tells the icons inside a button that it is being pressed. The theme puts
/// one around every button's content (`pressGiveForeground`).
class PressScope extends InheritedWidget {
  const PressScope({super.key, required this.pressed, required super.child});

  final bool pressed;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PressScope>()?.pressed ??
      false;

  @override
  bool updateShouldNotify(PressScope old) => old.pressed != pressed;
}

/// An icon that moves once, in a way that fits what it stands for, when the
/// button around it is pressed or when [active] turns on. It is the same
/// glyph as [Icon]; with animations turned off it stays still.
class MotionIcon extends StatefulWidget {
  const MotionIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.motion,
    this.active,
  });

  final IconData icon;
  final double? size;
  final Color? color;

  /// Defaults to the motion that fits [icon]; see [motionOf].
  final IconMotion? motion;

  /// Plays each time this turns true (a tab being picked). Leave null to
  /// follow the press of the button around the icon.
  final bool? active;

  /// The motion that fits [icon].
  static IconMotion motionOf(IconData icon) {
    if (icon == AppIcons.arrowsClockwise) return IconMotion.spin;
    if (icon == AppIcons.trash) return IconMotion.wiggle;
    if (icon == AppIcons.plus) return IconMotion.quarterTurn;
    if (icon == AppIcons.downloadSimple) return IconMotion.drop;
    if (icon == AppIcons.camera || icon == AppIcons.x) {
      return IconMotion.squeeze;
    }
    return IconMotion.hop;
  }

  @override
  State<MotionIcon> createState() => _MotionIconState();
}

class _MotionIconState extends State<MotionIcon>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  var _was = false;

  bool get _on => widget.active ?? PressScope.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _react();
  }

  @override
  void didUpdateWidget(MotionIcon old) {
    super.didUpdateWidget(old);
    _react();
  }

  void _react() {
    final on = _on;
    if (on && !_was) {
      final duration = AppMotion.of(context, AppMotion.slide);
      if (duration != Duration.zero) {
        _controller
          ..duration = duration
          ..forward(from: 0);
      }
    }
    _was = on;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// [t] runs 0→1; every motion ends where it began (a quarter turn of a
  /// plus looks the same).
  Matrix4 _transform(double t) {
    final eased = AppMotion.ease.transform(t);
    final there = math.sin(math.pi * t);
    return switch (widget.motion ?? MotionIcon.motionOf(widget.icon)) {
      IconMotion.spin => Matrix4.rotationZ(2 * math.pi * eased),
      IconMotion.quarterTurn => Matrix4.rotationZ(math.pi / 2 * eased),
      IconMotion.wiggle => Matrix4.rotationZ(
        0.28 * math.sin(3 * math.pi * t) * (1 - t),
      ),
      IconMotion.squeeze => Matrix4.diagonal3Values(
        1 - 0.2 * there,
        1 - 0.2 * there,
        1,
      ),
      IconMotion.drop => Matrix4.translationValues(0, 4 * there, 0),
      IconMotion.hop => Matrix4.translationValues(0, -4 * there, 0),
    };
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform(
        alignment: Alignment.center,
        transform: _controller.isAnimating
            ? _transform(_controller.value)
            : Matrix4.identity(),
        child: child,
      ),
      child: Icon(widget.icon, size: widget.size, color: widget.color),
    );
  }
}
