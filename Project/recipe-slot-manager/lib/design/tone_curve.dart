import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// The tone curve HIGHLIGHT and SHADOW bend, drawn over the camera's own
/// (dashed). A picture of the direction, not the camera's exact curve.
class ToneCurve extends StatelessWidget {
  const ToneCurve({
    super.key,
    required this.highlight,
    required this.shadow,
    this.baseHighlight,
    this.baseShadow,
  });

  final double highlight;
  final double shadow;

  /// The values compared with. Null draws no second curve.
  final double? baseHighlight;
  final double? baseShadow;

  /// Output (0–1) for input [x] (0–1). Highlight lifts the top, shadow
  /// deepens the bottom.
  static double at(double x, double highlight, double shadow) {
    final top = Curves.easeInOut.transform(((x - 0.4) / 0.55).clamp(0, 1));
    final bottom = 1 - Curves.easeInOut.transform((x / 0.6).clamp(0, 1));
    final y = x + 0.05 * highlight * top * x - 0.05 * shadow * bottom * (1 - x);
    return y.clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '톤 곡선',
      // Small on purpose: it shows a direction, not a measurement.
      child: SizedBox(
        height: 96,
        child: TweenAnimationBuilder<Offset>(
          tween: Tween(end: Offset(highlight, shadow)),
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.ease,
          builder: (context, now, _) => CustomPaint(
            painter: _CurvePainter(
              highlight: now.dx,
              shadow: now.dy,
              baseHighlight: baseHighlight,
              baseShadow: baseShadow,
            ),
          ),
        ),
      ),
    );
  }
}

class _CurvePainter extends CustomPainter {
  const _CurvePainter({
    required this.highlight,
    required this.shadow,
    this.baseHighlight,
    this.baseShadow,
  });

  final double highlight;
  final double shadow;
  final double? baseHighlight;
  final double? baseShadow;

  Path _path(Size size, double h, double s) {
    final path = Path()..moveTo(0, size.height);
    for (var i = 1; i <= 40; i++) {
      final x = i / 40;
      path.lineTo(x * size.width, (1 - ToneCurve.at(x, h, s)) * size.height);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppColors.line
      ..strokeWidth = 1;
    for (var i = 1; i < 4; i++) {
      final x = size.width * i / 4;
      final y = size.height * i / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    canvas.drawRect(Offset.zero & size, grid..style = PaintingStyle.stroke);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    if ((baseHighlight ?? highlight) != highlight ||
        (baseShadow ?? shadow) != shadow) {
      canvas.drawPath(
        _path(size, baseHighlight ?? highlight, baseShadow ?? shadow),
        line..color = AppColors.textDim,
      );
    }
    canvas.drawPath(
      _path(size, highlight, shadow),
      line
        ..color = AppColors.accent
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CurvePainter old) =>
      old.highlight != highlight ||
      old.shadow != shadow ||
      old.baseHighlight != baseHighlight ||
      old.baseShadow != baseShadow;
}
