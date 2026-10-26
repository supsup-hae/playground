import 'package:flutter/widgets.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 마크의 판. 형태 수치는 `tool/app_icon.py` 의 `FULL`·`SMALL` 과 같다(256 격자).
/// 아이콘을 바꾸면 이 값도 함께 바꾼다.
enum BrandMarkPlate {
  /// 점 7개(C1–C7). 33px 이상.
  full(
    slotHalf: 10,
    slotEnd: 138,
    dots: [
      (x: 40, radius: 4.5, red: true),
      (x: 56, radius: 4.5, red: false),
      (x: 72, radius: 4.5, red: false),
      (x: 88, radius: 4.5, red: false),
      (x: 104, radius: 4.5, red: false),
      (x: 120, radius: 4.5, red: false),
      (x: 136, radius: 4.5, red: false),
    ],
  ),

  /// 점 하나. 32px 이하에서는 점 7개가 뭉개진다.
  small(slotHalf: 18, slotEnd: 132, dots: [(x: 50, radius: 12, red: true)]);

  const BrandMarkPlate({
    required this.slotHalf,
    required this.slotEnd,
    required this.dots,
  });

  /// 슬롯 높이의 절반과 슬롯 오른쪽 끝(반원 시작) x.
  final double slotHalf;
  final double slotEnd;
  final List<({double x, double radius, bool red})> dots;

  static BrandMarkPlate forSize(double size) => size <= 32 ? small : full;
}

/// 어두운 바탕용 브랜드 마크: 실버 상판과 블랙 바디로 나뉜 다이얼, 그 경계의 슬롯과 점.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Recipe Slot Manager',
      image: true,
      child: CustomPaint(
        size: Size.square(size),
        painter: _BrandMarkPainter(BrandMarkPlate.forSize(size)),
      ),
    );
  }
}

class _BrandMarkPainter extends CustomPainter {
  const _BrandMarkPainter(this.plate);

  final BrandMarkPlate plate;

  // 256 격자의 다이얼 (`tool/app_icon.py` 의 R, CX, CY, SEAM).
  static const _radius = 104.0;
  static const _center = Offset(128, 128);
  static const _seam = 112.0;

  // 어두운 바탕 색 (`assets/brand/mark-on-dark.svg`).
  static const _body = Color(0xFF34373C);

  @override
  void paint(Canvas canvas, Size size) {
    // 다이얼(지름 208)이 상자를 채우도록 격자를 옮기고 줄인다.
    final scale = size.width / (_radius * 2);
    canvas
      ..scale(scale)
      ..translate(_radius - _center.dx, _radius - _center.dy);

    final dial = Path()
      ..addOval(Rect.fromCircle(center: _center, radius: _radius));
    final slot = Path()
      ..addRRect(
        RRect.fromLTRBAndCorners(
          0,
          _seam - plate.slotHalf,
          plate.slotEnd + plate.slotHalf,
          _seam + plate.slotHalf,
          topRight: Radius.circular(plate.slotHalf),
          bottomRight: Radius.circular(plate.slotHalf),
        ),
      );
    Path half(double top, double bottom) => Path.combine(
      PathOperation.difference,
      Path.combine(
        PathOperation.intersect,
        dial,
        Path()..addRect(Rect.fromLTRB(0, top, 256, bottom)),
      ),
      slot,
    );

    canvas
      ..drawPath(half(0, _seam), Paint()..color = AppColors.text)
      ..drawPath(half(_seam, 256), Paint()..color = _body);
    for (final dot in plate.dots) {
      canvas.drawCircle(
        Offset(dot.x, _seam),
        dot.radius,
        Paint()..color = dot.red ? AppColors.accent : AppColors.text,
      );
    }
  }

  @override
  bool shouldRepaint(_BrandMarkPainter old) => old.plate != plate;
}
