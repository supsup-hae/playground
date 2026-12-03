import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

// Small motion inside a screen: things appearing, giving under a press,
// values rolling over, a refusal's shake. Screen changes live in the other
// files of this folder.

/// Brings [child] in when it first appears: it fades in while rising, and
/// items with a higher [index] follow, each a little sooner after the one
/// before ([AppMotion.waveMs]), so a group arrives as one wave. With
/// animations turned off it is just there.
class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    this.index = 0,
    this.blur = false,
    required this.child,
  });

  /// Place in the run. Items past the wave start with its last one.
  final int index;

  /// Also comes into focus from a 4px blur, rising only 4px: for rare,
  /// small groups (an empty screen, the seven slot cards once read), not
  /// long lists.
  final bool blur;
  final Widget child;

  /// How long the item at [index] waits before it starts.
  static Duration delayOf(int index) => Duration(
    milliseconds:
        AppMotion.waveMs[index.clamp(0, AppMotion.waveMs.length - 1).toInt()],
  );

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late Animation<double> _in = const AlwaysStoppedAnimation(1);
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.of(context, AppMotion.move) == Duration.zero) return;
    final wait = Reveal.delayOf(widget.index);
    final total = wait + AppMotion.move;
    // One controller covers the wait too, so no timer is left pending.
    _in = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        wait.inMicroseconds / total.inMicroseconds,
        1,
        curve: AppMotion.ease,
      ),
    );
    _controller
      ..duration = total
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _in,
      // Screen readers get the content at once, not after the fade.
      alwaysIncludeSemantics: true,
      child: AnimatedBuilder(
        animation: _in,
        builder: (context, child) {
          final left = 1 - _in.value;
          final moved = Transform.translate(
            offset: Offset(0, (widget.blur ? 4 : AppMotion.waveRise) * left),
            child: child,
          );
          if (!widget.blur || left == 0) return moved;
          return ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 2 * left, sigmaY: 2 * left),
            child: moved,
          );
        },
        child: widget.child,
      ),
    );
  }
}

/// Makes [child] give a little under a finger or a click, then spring back.
/// It only watches the pointer, so taps still reach what is inside.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});

  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  var _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? AppMotion.pressScale : 1,
        duration: AppMotion.of(
          context,
          _down ? AppMotion.press : AppMotion.release,
        ),
        curve: AppMotion.ease,
        child: widget.child,
      ),
    );
  }
}

/// Shows [child]; when it is replaced by one with another key the new one
/// rolls up into place like a dial number. The old one leaves at once.
class RollSwitcher extends StatelessWidget {
  const RollSwitcher({
    super.key,
    required this.child,
    this.alignment = Alignment.centerRight,
    this.hug = false,
  });

  final Widget child;
  final Alignment alignment;

  /// Takes only the width of [child] (a button's label) instead of all the
  /// room it is given.
  final bool hug;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fade),
      reverseDuration: Duration.zero,
      switchInCurve: AppMotion.ease,
      layoutBuilder: (current, previous) => Align(
        alignment: alignment,
        widthFactor: hug ? 1 : null,
        heightFactor: hug ? 1 : null,
        child: current,
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.4),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Scrolling that stretches past the ends and springs back on every
/// platform, with no glow.
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

/// Makes a button give under the press: its plate and its label shrink
/// together, then spring back. Used by the theme for every button.
Widget pressGive(BuildContext context, Set<WidgetState> states, Widget? child) {
  final down = states.contains(WidgetState.pressed);
  return AnimatedScale(
    scale: down ? AppMotion.pressScale : 1,
    duration: AppMotion.of(context, down ? AppMotion.press : AppMotion.release),
    curve: AppMotion.ease,
    child: child,
  );
}

/// [pressGive] for a button's content: it also tells the icons inside that
/// the button is pressed, so a [MotionIcon] can play.
Widget pressGiveForeground(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) => PressScope(
  pressed: states.contains(WidgetState.pressed),
  child: pressGive(context, states, child),
);

/// One card arriving where it stands: it grows from
/// [AppMotion.arriveScale] while coming into focus from a 6px blur (300ms),
/// then, with [shake], shakes once ([shakeOffset], 300ms): a refusal, such
/// as the camera connection failing. With animations turned off it is just
/// there.
class Arrive extends StatefulWidget {
  const Arrive({super.key, this.shake = false, required this.child});

  final bool shake;
  final Widget child;

  static const _grow = 300, _shake = 300;

  @override
  State<Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<Arrive> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  var _started = false;

  int get _total => Arrive._grow + (widget.shake ? Arrive._shake : 0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.of(context, AppMotion.move) == Duration.zero) {
      _controller.value = 1;
      return;
    }
    _controller
      ..duration = Duration(milliseconds: _total)
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    child: widget.child,
    builder: (context, child) {
      final t = _controller.value * _total;
      final grow = AppMotion.ease.transform((t / Arrive._grow).clamp(0.0, 1.0));
      final shake = widget.shake && t > Arrive._grow
          ? shakeOffset(((t - Arrive._grow) / Arrive._shake).clamp(0.0, 1.0))
          : 0.0;
      final left = 1 - grow;
      Widget out = Transform.translate(
        offset: Offset(shake, 0),
        child: Transform.scale(
          scale: AppMotion.arriveScale + (1 - AppMotion.arriveScale) * grow,
          child: child,
        ),
      );
      if (left > 0) {
        out = ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 3 * left, sigmaY: 3 * left),
          child: out,
        );
      }
      return Opacity(opacity: grow, child: out);
    },
  );
}

/// A refusal's shake at [t] (0–1): 0, −4, 4, −3, 2, 0 px sideways. The save
/// popup and the sign-in password field use it.
double shakeOffset(double t) {
  const keys = [0.0, -4.0, 4.0, -3.0, 2.0, 0.0];
  final x = t * (keys.length - 1);
  final i = x.floor().clamp(0, keys.length - 2);
  return lerpDouble(keys[i], keys[i + 1], x - i)!;
}
