import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// A page pushed over the current screen. Opening takes [AppMotion.open],
/// going back the quicker [AppMotion.close]; with reduce motion both are a
/// short dissolve. If the page was opened from a card wrapped in [OpenFrom],
/// it grows out of that card and shrinks back into it.
class AppPageRoute<T> extends MaterialPageRoute<T> {
  AppPageRoute({required super.builder, super.settings})
    : origin = PressOrigin.take();

  /// Where the page grows from, in screen coordinates; null to come forward
  /// from the middle.
  final Rect? origin;

  /// Pages stop at the same width as the tabs behind them.
  @override
  Widget buildContent(BuildContext context) =>
      MaxBodyWidth(child: super.buildContent(context));

  @override
  Duration get transitionDuration =>
      AppMotion.systemReduced ? AppMotion.fade : AppMotion.open;

  @override
  Duration get reverseTransitionDuration =>
      AppMotion.systemReduced ? AppMotion.fade : AppMotion.close;
}

/// The last card pressed that opens a page, kept for a moment so the page
/// pushed right after can grow out of it.
abstract final class PressOrigin {
  static Rect? _rect;
  static DateTime? _at;

  /// A press older than this did not open the page now being pushed.
  static const _fresh = Duration(seconds: 1);

  static void record(Rect rect) {
    _rect = rect;
    _at = DateTime.now();
  }

  /// Forgets the press (it became a drag, so it opens nothing).
  static void clear() {
    _rect = null;
    _at = null;
  }

  /// The recorded press if it is fresh, once.
  static Rect? take() {
    final at = _at;
    final rect = _rect;
    _rect = null;
    _at = null;
    if (at == null || DateTime.now().difference(at) > _fresh) return null;
    return rect;
  }
}

/// A card that opens a page: the page grows out of it ([AppPageRoute]).
/// It only watches the pointer, so taps still reach what is inside.
class OpenFrom extends StatelessWidget {
  const OpenFrom({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    Offset? down;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        final box = context.findRenderObject();
        if (box is! RenderBox || !box.hasSize) return;
        down = event.position;
        PressOrigin.record(box.localToGlobal(Offset.zero) & box.size);
      },
      onPointerMove: (event) {
        final from = down;
        if (from != null && (event.position - from).distance > kTouchSlop) {
          down = null;
          PressOrigin.clear();
        }
      },
      child: child,
    );
  }
}

/// Going deeper, a pull of focus. The opened page grows out of the card it
/// was opened from ([AppPageRoute.origin]), or without one comes forward
/// from a little smaller; it fades in either way. The page behind moves
/// past the lens, growing a little and fading out. Going back runs it in
/// reverse. With reduce motion it is a plain dissolve.
class FocusPullTransitionsBuilder extends PageTransitionsBuilder {
  const FocusPullTransitionsBuilder();

  static final _ease = CurveTween(curve: AppMotion.ease);
  static final _comeForward = Tween(begin: 0.94, end: 1.0).chain(_ease);
  static final _passBy = Tween(begin: 1.0, end: 1.04).chain(_ease);
  static final _fadeIn = CurveTween(curve: const Interval(0, 0.5));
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
    if (AppMotion.reduced(context)) {
      return FadeTransition(
        opacity: animation,
        child: FadeTransition(
          opacity: ReverseAnimation(secondaryAnimation),
          child: child,
        ),
      );
    }
    final origin = route is AppPageRoute<T> ? route.origin : null;
    final behind = FadeTransition(
      opacity: secondaryAnimation.drive(_fadeOut),
      child: ScaleTransition(
        scale: secondaryAnimation.drive(_passBy),
        child: child,
      ),
    );
    return FadeTransition(
      opacity: animation.drive(_fadeIn),
      child: origin == null
          ? ScaleTransition(scale: animation.drive(_comeForward), child: behind)
          : _GrowFrom(origin: origin, animation: animation, child: behind),
    );
  }
}

/// Clips [child] to a rectangle that grows from [origin] to the whole page.
class _GrowFrom extends AnimatedWidget {
  const _GrowFrom({
    required this.origin,
    required Animation<double> animation,
    required this.child,
  }) : super(listenable: animation);

  final Rect origin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = AppMotion.ease.transform(
      (listenable as Animation<double>).value.clamp(0.0, 1.0),
    );
    if (t == 1) return child;
    return ClipPath(
      clipper: _GrowClipper(origin: origin, t: t),
      child: child,
    );
  }
}

class _GrowClipper extends CustomClipper<Path> {
  const _GrowClipper({required this.origin, required this.t});

  final Rect origin;
  final double t;

  @override
  Path getClip(Size size) {
    // shortcut: the page is taken to fill the screen from its top left, as
    // pages on the app's one navigator do; a nested navigator would need the
    // origin turned into its own coordinates.
    final rect = Rect.lerp(origin, Offset.zero & size, t)!;
    final radius = Radius.circular(AppRadius.lg * (1 - t));
    return Path()..addRRect(RRect.fromRectAndRadius(rect, radius));
  }

  @override
  bool shouldReclip(_GrowClipper old) => old.t != t || old.origin != origin;
}
