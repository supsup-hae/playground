import 'package:flutter/widgets.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// The app's small "working" sign: the brand mark stands still and its red
/// dot breathes, growing and settling once a round, the way the dots move
/// along the slot on the waiting dial (2026-12-01; it used to turn whole).
/// Stands still when animations are turned off.
class BrandSpinner extends StatefulWidget {
  const BrandSpinner({super.key, this.size = 18, this.label = '작업 중'});

  final double size;
  final String label;

  @override
  State<BrandSpinner> createState() => _BrandSpinnerState();
}

class _BrandSpinnerState extends State<BrandSpinner>
    with SingleTickerProviderStateMixin {
  // One breath takes as long as one round of the waiting dial loader.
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

  /// The red dot over one round (BrandSpinner board, `breathe`): it grows
  /// to 1.35 and dims to 0.8 by 45%, then settles back for the rest.
  static const _peakAt = 0.45, _peakScale = 1.35, _peakAlpha = 0.8;

  static double _swell(double t) => t < _peakAt
      ? AppMotion.ease.transform(t / _peakAt)
      : 1 - AppMotion.ease.transform((t - _peakAt) / (1 - _peakAt));

  static double _breath(double t) => 1 + (_peakScale - 1) * _swell(t);

  static double _alpha(double t) => 1 - (1 - _peakAlpha) * _swell(t);

  @override
  Widget build(BuildContext context) {
    final plate = BrandMarkPlate.forSize(widget.size);
    return Semantics(
      label: widget.label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              size: Size.square(widget.size),
              painter: BrandMarkPainter(
                plate,
                dots: [
                  for (final dot in plate.dots)
                    (
                      color: dot.red
                          ? AppColors.accent.withValues(
                              alpha: _alpha(_controller.value),
                            )
                          : AppColors.text,
                      scale: dot.red ? _breath(_controller.value) : 1,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
