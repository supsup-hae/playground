import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// An icon control that shows a state and acts on it (camera connection,
/// sync, reading C1–C7) in place of a worded button. [label] names what a
/// press does and is read out and shown on hover; it is not drawn. A new
/// state's icon grows in from 0.9 as the old one fades, and [busy] turns
/// the icon until the work ends.
class StateIcon extends StatefulWidget {
  const StateIcon({
    super.key,
    required this.icon,
    required this.label,
    this.color = AppColors.text,
    this.onPressed,
    this.busy = false,
  });

  /// One turn while [busy].
  static const turn = Duration(milliseconds: 1200);

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  State<StateIcon> createState() => _StateIconState();
}

class _StateIconState extends State<StateIcon>
    with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: StateIcon.turn);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(StateIcon old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    // Less motion: the busy icon holds still; its label still says so.
    final still = AppMotion.of(context, StateIcon.turn) == Duration.zero;
    if (widget.busy && !still) {
      if (!_spin.isAnimating) _spin.repeat();
    } else {
      _spin
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final side = AppBreakpoints.iconTap(context);
    final icon = RotationTransition(
      key: ValueKey((widget.icon, widget.color)),
      turns: _spin,
      child: Icon(widget.icon, size: 20, color: widget.color),
    );
    return IconButton(
      tooltip: widget.label,
      onPressed: widget.onPressed,
      style: IconButton.styleFrom(
        fixedSize: side,
        minimumSize: side,
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        disabledForegroundColor: widget.color,
      ),
      icon: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fade),
        switchInCurve: AppMotion.ease,
        switchOutCurve: AppMotion.ease,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: 0.9, end: 1.0).animate(animation),
            child: child,
          ),
        ),
        child: icon,
      ),
    );
  }
}
