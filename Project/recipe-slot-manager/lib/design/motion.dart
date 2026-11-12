import 'package:flutter/widgets.dart';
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
        duration: AppMotion.of(context, AppMotion.press),
        curve: _down ? AppMotion.ease : AppMotion.spring,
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
