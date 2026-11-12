import 'package:flutter/widgets.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// The app's small "working" sign: the brand dial turning, its red dot going
/// round. Stands still when animations are turned off.
class BrandSpinner extends StatefulWidget {
  const BrandSpinner({super.key, this.size = 18, this.label = '작업 중'});

  final double size;
  final String label;

  @override
  State<BrandSpinner> createState() => _BrandSpinnerState();
}

class _BrandSpinnerState extends State<BrandSpinner>
    with SingleTickerProviderStateMixin {
  // One turn takes as long as one round of the waiting dial loader.
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.of(context, AppMotion.fade) == Duration.zero) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: RotationTransition(
            turns: _controller,
            child: BrandMark(size: widget.size),
          ),
        ),
      ),
    );
  }
}

/// Page change used across the app: the new page fades in while rising a
/// little, on the app's own curve.
class AppPageTransitionsBuilder extends PageTransitionsBuilder {
  const AppPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => riseIn(context, animation, child);
}

/// Fades [child] in while it rises a little. With animations turned off the
/// child just appears.
Widget riseIn(BuildContext context, Animation<double> animation, Widget child) {
  if (AppMotion.of(context, AppMotion.move) == Duration.zero) return child;
  final eased = CurvedAnimation(parent: animation, curve: AppMotion.ease);
  return FadeTransition(
    opacity: eased,
    child: SlideTransition(
      position: Tween(
        begin: const Offset(0, 0.02),
        end: Offset.zero,
      ).animate(eased),
      child: child,
    ),
  );
}
