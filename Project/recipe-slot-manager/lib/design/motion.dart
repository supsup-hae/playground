import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Brings [child] in when it first appears: it fades in while rising, and
/// items with a higher [index] follow a beat later, the way the dots light
/// up one after another on the dial. With animations turned off it is just
/// there.
class Reveal extends StatefulWidget {
  const Reveal({super.key, this.index = 0, required this.child});

  /// Place in the run. Late items do not wait longer than [_maxSteps] beats.
  final int index;
  final Widget child;

  static const _maxSteps = 8;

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
    final wait =
        AppMotion.stagger * widget.index.clamp(0, Reveal._maxSteps).toInt();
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
        builder: (context, child) => Transform.translate(
          offset: Offset(0, AppMotion.rise * (1 - _in.value)),
          child: child,
        ),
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
  });

  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.fade),
      reverseDuration: Duration.zero,
      switchInCurve: AppMotion.ease,
      layoutBuilder: (current, previous) =>
          Align(alignment: alignment, child: current),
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

/// Shows a dialog the way the rest of the app moves: it grows a little into
/// place on the spring curve while fading in, and leaves by fading out.
/// Use this instead of [showDialog].
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showGeneralDialog<T>(
  context: context,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: const Color(0x80000000),
  transitionDuration: AppMotion.of(context, AppMotion.move),
  pageBuilder: (context, _, _) => SafeArea(child: Builder(builder: builder)),
  transitionBuilder: (context, animation, _, child) {
    if (animation.status == AnimationStatus.reverse) {
      return FadeTransition(opacity: animation, child: child);
    }
    return FadeTransition(
      opacity: CurvedAnimation(parent: animation, curve: AppMotion.ease),
      child: ScaleTransition(
        scale: Tween(
          begin: AppMotion.dialogScale,
          end: 1.0,
        ).animate(CurvedAnimation(parent: animation, curve: AppMotion.ease)),
        child: child,
      ),
    );
  },
);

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

/// A refusal's shake at [t] (0–1): 0, −4, 4, −3, 2, 0 px sideways. The save
/// popup and the sign-in password field use it.
double shakeOffset(double t) {
  const keys = [0.0, -4.0, 4.0, -3.0, 2.0, 0.0];
  final x = t * (keys.length - 1);
  final i = x.floor().clamp(0, keys.length - 2);
  return lerpDouble(keys[i], keys[i + 1], x - i)!;
}

/// Sideways screen change, the turn of a dial: the screen swings along a
/// wide arc whose centre is far below it, as if it sat on the rim of a
/// large dial, and fades as it goes. Tabs and the next or previous photo
/// change this way. Transform and opacity only.
///
/// [turn] runs 0→1. [toward] is +1 when the new screen lies to the right
/// (a later tab, the next photo) and −1 to the left. With [entering] the
/// child is the screen coming in; otherwise the one going out.
Widget dialTurn({
  required Animation<double> turn,
  required int toward,
  required bool entering,
  required Widget child,
}) => AnimatedBuilder(
  animation: turn,
  child: child,
  builder: (context, child) {
    final t = AppMotion.ease.transform(turn.value.clamp(0.0, 1.0));
    final angle = toward * _dialSweep * (entering ? 1 - t : -t);
    // The one going out is gone by the half turn; the one coming in is
    // fully there by then, so the two never read as a double image.
    final opacity = entering
        ? (t * 2).clamp(0.0, 1.0)
        : (1 - t * 2).clamp(0.0, 1.0);
    return Opacity(
      opacity: opacity,
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.identity()
          ..translateByDouble(0, _dialPivot, 0, 1)
          ..rotateZ(angle)
          ..translateByDouble(0, -_dialPivot, 0, 1),
        child: child,
      ),
    );
  },
);

/// How far a screen swings in [dialTurn] and how far below the screen the
/// centre of that dial is.
const _dialSweep = 5 * math.pi / 180;
const _dialPivot = 1600.0;

/// Going deeper, a pull of focus: the opened screen comes forward from a
/// little smaller as it fades in, while the one behind moves past the lens,
/// growing a little and fading out. Going back runs it in reverse. Used for
/// every pushed page; transform and opacity only.
class FocusPullTransitionsBuilder extends PageTransitionsBuilder {
  const FocusPullTransitionsBuilder();

  static final _ease = CurveTween(curve: AppMotion.ease);
  static final _comeForward = Tween(begin: 0.94, end: 1.0).chain(_ease);
  static final _passBy = Tween(begin: 1.0, end: 1.06).chain(_ease);
  static final _fadeIn = CurveTween(curve: const Interval(0, 0.7));
  static final _fadeOut = Tween(
    begin: 1.0,
    end: 0.0,
  ).chain(CurveTween(curve: const Interval(0, 0.7)));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (AppMotion.of(context, AppMotion.move) == Duration.zero) return child;
    return FadeTransition(
      opacity: animation.drive(_fadeIn),
      child: ScaleTransition(
        scale: animation.drive(_comeForward),
        child: FadeTransition(
          opacity: secondaryAnimation.drive(_fadeOut),
          child: ScaleTransition(
            scale: secondaryAnimation.drive(_passBy),
            child: child,
          ),
        ),
      ),
    );
  }
}
