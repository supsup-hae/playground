import 'dart:math' as math;

import 'package:recipe_slot_manager/util/step_value.dart';

/// 눈금 하나. [major] 면 숫자를 적는 큰 눈금이다.
typedef DialTick = ({double value, bool major});

/// 다이얼 노브의 계산: 값과 각도, 손가락이 돈 각도에서 값, 숫자 간격.
///
/// Angles are in degrees, clockwise +, 0° at the top of the disc. Value 0 is
/// at the top and the ends lie [halfSweep] either side of it, values growing
/// counter-clockwise, so turning the disc clockwise raises the value as on a
/// real dial. The index is fixed on the left (−90°) and the disc turns.
final class DialGeometry {
  const DialGeometry({
    required this.min,
    required this.max,
    required this.step,
    this.halfSweep = 150,
  });

  final double min;
  final double max;
  final double step;

  /// 가운데(0)에서 끝 값까지의 각도. 값 범위 전체는 그 두 배(300°)에 편다.
  final double halfSweep;

  /// 숫자 사이에 둘 최소 간격(호의 길이, 논리 픽셀).
  static const minLabelGap = 17.0;

  double get degreesPerUnit => halfSweep / math.max(min.abs(), max.abs());

  /// The angle of [value]'s mark on the disc.
  double markAngle(double value) => -value * degreesPerUnit;

  /// [value] 가 왼쪽 인덱스에 오도록 판을 돌릴 각도.
  double discRotation(double value) => -90 - markAngle(value);

  double snap(double value) =>
      snapToStep(value.clamp(min, max), min: min, max: max, step: step);

  /// 숫자를 적을 값. 반지름 [radius] 에서 숫자 사이가 [minLabelGap] 이상이 되는 가장 작은
  /// 정수 간격을 고르되, 끝 값이 빠지지 않도록 범위의 양 끝을 나누어떨어지게 하는 간격을 앞세운다.
  List<double> labelValues({required double radius}) {
    final every = _labelEvery(radius);
    return [
      for (var v = (min / every).ceil() * every; v <= max; v += every)
        v.toDouble(),
    ];
  }

  /// 칸마다 눈금. 숫자를 적는 값은 큰 눈금.
  List<DialTick> ticks({required double radius}) {
    final labels = labelValues(radius: radius).toSet();
    final count = ((max - min) / step).round();
    return [
      for (var i = 0; i <= count; i++)
        (value: min + i * step, major: labels.contains(min + i * step)),
    ];
  }

  int _labelEvery(double radius) {
    final perUnit = radius * degreesPerUnit * math.pi / 180;
    final span = (max - min).round();
    int? fallback;
    for (var every = 1; every <= span; every++) {
      if (perUnit * every < minLabelGap) continue;
      fallback ??= every;
      if (min % every == 0 && max % every == 0) return every;
    }
    return fallback ?? span;
  }
}
