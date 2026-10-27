import 'dart:math' as math;

import 'package:recipe_slot_manager/util/step_value.dart';

/// 눈금 하나. [major] 면 숫자를 적는 큰 눈금이다.
typedef DialTick = ({double value, bool major});

/// 다이얼 노브의 계산: 값과 각도, 손가락이 돈 각도에서 값, 숫자 간격.
///
/// 각도는 도 단위이고 시계 방향이 +, 0° 가 판의 위쪽이다. 값 0 이 판의 위쪽에 있고, 끝 값은
/// 위쪽에서 [halfSweep] 만큼 떨어진다. 인덱스는 왼쪽(−90°)에 고정되어 판이 돈다.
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

  /// 판 위에서 [value] 눈금의 각도.
  double markAngle(double value) => value * degreesPerUnit;

  /// [value] 가 왼쪽 인덱스에 오도록 판을 돌릴 각도.
  double discRotation(double value) => -90 - markAngle(value);

  /// [start] 에서 판을 [turnedDegrees] 만큼 돌렸을 때 인덱스에 오는 값(칸에 맞춤).
  /// 판을 시계 방향으로 돌리면 작은 값이 인덱스로 온다.
  double valueAfterTurn(double start, double turnedDegrees) =>
      snap(start - turnedDegrees / degreesPerUnit);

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
