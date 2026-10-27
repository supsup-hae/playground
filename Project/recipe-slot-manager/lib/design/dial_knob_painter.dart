import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:recipe_slot_manager/design/dial_geometry.dart';

/// 실버 노브의 크기. 위젯 배치와 그리기가 같은 값을 쓴다.
abstract final class DialKnobMetrics {
  /// 판(돌기 테 포함)의 반지름.
  static const radius = 64.0;

  /// 돌기 테의 두께. 그 안쪽이 금속 면이다.
  static const rim = 5.0;

  /// 숫자 중심이 놓이는 반지름.
  static const labelRadius = 36.0;

  /// 판 바깥 왼쪽에 인덱스를 두는 여백과 위쪽 여백.
  static const indexGutter = 14.0;
  static const top = 4.0;

  static const boxSize = Size(indexGutter + radius * 2, top + radius * 2 + 4);
  static const center = Offset(indexGutter + radius, top + radius);
}

/// 깎아 돌린 실버의 색.
abstract final class _Metal {
  static const knurlDark = Color(0xFF8A8C8E);
  static const knurlLight = Color(0xFFFAFAFA);
  static const edge = Color(0xFF9C9EA0);
  static const engraving = Color(0xFF111111);

  /// 깎은 금속의 빛: 밝은 결과 어두운 결이 비스듬히 두 번씩 돈다.
  static const spun = [
    Color(0xFFFFFFFF),
    Color(0xFFC6C7C8),
    Color(0xFFF1F2F2),
    Color(0xFFABADAF),
    Color(0xFFFFFFFF),
    Color(0xFFC6C7C8),
    Color(0xFFF1F2F2),
    Color(0xFFABADAF),
    Color(0xFFFFFFFF),
  ];
}

/// 제자리에 있는 금속 면과, 가끔 스치는 빛줄기. 판이 돌아도 빛은 돌지 않는다.
/// [glint] 는 빛줄기 한 번의 진행(0–1)이다. null 이거나 0·1 이면 빛줄기를 그리지 않는다.
class DialFacePainter extends CustomPainter {
  DialFacePainter({this.glint}) : super(repaint: glint);

  final Animation<double>? glint;

  @override
  void paint(Canvas canvas, Size size) {
    const r = DialKnobMetrics.radius - DialKnobMetrics.rim;
    final center = size.center(Offset.zero);
    final face = Rect.fromCircle(center: center, radius: r);
    final circle = Path()..addOval(face);

    canvas
      ..drawCircle(
        center,
        DialKnobMetrics.radius,
        Paint()
          ..color = const Color(0x80000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      )
      ..drawCircle(
        center,
        r,
        Paint()
          ..shader = SweepGradient(
            colors: _Metal.spun,
            transform: const GradientRotation(-55 * math.pi / 180),
          ).createShader(face),
      )
      ..drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.52),
            radius: 0.44,
            colors: [
              const Color(0xFFFFFFFF).withValues(alpha: 0.95),
              const Color(0x00FFFFFF),
            ],
          ).createShader(face),
      )
      // 위는 밝고 아래는 어두운 깎인 가장자리.
      ..drawCircle(
        center,
        r,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x73FFFFFF),
              Color(0x00FFFFFF),
              Color(0x00000000),
              Color(0x29000000),
            ],
            stops: [0, 0.22, 0.78, 1],
          ).createShader(face),
      )
      ..drawCircle(
        center,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = _Metal.edge,
      );

    final phase = glint?.value;
    if (phase == null || phase <= 0 || phase >= 1) return;
    final t = Curves.easeInOut.transform(phase);
    final band = face.width * 0.6;
    final x = face.left + (-1.3 + 2.6 * t) * band;
    canvas
      ..save()
      ..clipPath(circle)
      ..translate(x + band / 2, center.dy)
      ..rotate(25 * math.pi / 180);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: band,
      height: face.height * 1.6,
    );
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0x00FFFFFF), Color(0xBFFFFFFF), Color(0x00FFFFFF)],
          ).createShader(rect),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(DialFacePainter old) => old.glint != glint;
}

/// 판과 함께 도는 돌기 테·눈금·숫자. 판의 위쪽(0°)이 값 0 이고 회전은 위젯이 맡는다.
class DialMarksPainter extends CustomPainter {
  const DialMarksPainter({
    required this.ticks,
    required this.labels,
    required this.labelStyle,
    required this.geometry,
  });

  final List<DialTick> ticks;

  /// (값, 판에 새길 글자).
  final List<({double value, String text})> labels;
  final TextStyle labelStyle;
  final DialGeometry geometry;

  @override
  void paint(Canvas canvas, Size size) {
    const r = DialKnobMetrics.radius;
    const rim = DialKnobMetrics.rim;
    final center = size.center(Offset.zero);
    final ring = Rect.fromCircle(center: center, radius: r);

    canvas.drawCircle(
      center,
      r - rim / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rim
        ..shader = const SweepGradient(
          endAngle: 4 * math.pi / 180,
          tileMode: TileMode.repeated,
          colors: [
            _Metal.knurlDark,
            _Metal.knurlDark,
            _Metal.knurlLight,
            _Metal.knurlLight,
          ],
          stops: [0, 0.5, 0.5, 1],
        ).createShader(ring),
    );

    final tickPaint = Paint()
      ..color = _Metal.engraving
      ..strokeWidth = 2;
    const outer = r - rim - 2;
    for (final (:value, :major) in ticks) {
      final length = value == 0 ? 9.0 : (major ? 7.0 : 4.0);
      final a = _radians(geometry.markAngle(value));
      canvas.drawLine(
        center + _polar(outer, a),
        center + _polar(outer - length, a),
        tickPaint,
      );
    }

    for (final (:value, :text) in labels) {
      final a = _radians(geometry.markAngle(value));
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: labelStyle.copyWith(color: _Metal.engraving),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      // 왼쪽 인덱스에 왔을 때 똑바로 서도록 +90° 더 돌린다.
      canvas
        ..save()
        ..translate(
          center.dx + DialKnobMetrics.labelRadius * math.sin(a),
          center.dy - DialKnobMetrics.labelRadius * math.cos(a),
        )
        ..rotate(a + math.pi / 2);
      painter.paint(canvas, Offset(-painter.width / 2, -painter.height / 2));
      canvas.restore();
      painter.dispose();
    }
  }

  static double _radians(double degrees) => degrees * math.pi / 180;

  /// 위쪽이 0, 시계 방향이 + 인 각도 [a] 에서 반지름 [length] 인 점.
  static Offset _polar(double length, double a) =>
      Offset(length * math.sin(a), -length * math.cos(a));

  @override
  bool shouldRepaint(DialMarksPainter old) =>
      !listEquals(old.ticks, ticks) ||
      !listEquals(old.labels, labels) ||
      old.labelStyle != labelStyle;
}
