import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 카메라에서 C1–C7 을 읽는 동안 보이는 다이얼 회전 로딩.
///
/// 마크가 다이얼을 돌려 맞추듯 돌아 들어와 눈금에서 멈추고, C1부터 C7까지 점이 차례로 켜진 뒤
/// [model] 이 나타난다. [DialSpinLoader.waiting] 은 카메라가 없을 때로, 점이 C1부터 C7까지
/// 천천히 계속 돈다. 움직임 줄이기면 움직이지 않고 끝난 모습(대기는 꺼진 모습)으로 둔다.
class DialSpinLoader extends StatefulWidget {
  const DialSpinLoader({super.key, required String this.model, this.size = 144})
    : waiting = false;

  const DialSpinLoader.waiting({super.key, this.size = 144})
    : model = null,
      waiting = true;

  /// 읽는 카메라 기종(X-T5). 대기면 null.
  final String? model;
  final bool waiting;

  /// 마크 지름.
  final double size;

  /// 슬롯 번호(1부터)의 이름 글자. 시험에서 찾는다.
  static ValueKey<String> labelKey(int slot) => ValueKey('dial-loader-c$slot');

  @override
  State<DialSpinLoader> createState() => _DialSpinLoaderState();
}

// 시안(`design/canvas/LoadingScreen.dc.html` 다이얼 회전)의 시간표(ms).
const _spinMs = 860;
const _ticksMs = 1100;
const _dotStart = 900;
const _dotStep = 120;
const _dotMs = 520;
const _labelDelay = 120;
const _labelMs = 260;
const _modelAt = _dotStart + 6 * _dotStep + 200;
const _introMs = _modelAt + 300;
const _waitMs = 1600;

/// 돌아 들어올 때 살짝 지나쳤다 멈추는 곡선.
const _spinCurve = Cubic(0.2, 0.85, 0.25, 1.12);

class _DialSpinLoaderState extends State<DialSpinLoader>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.waiting ? _waitMs : _introMs),
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    final still = AppMotion.of(context, AppMotion.fade) == Duration.zero;
    if (widget.waiting) {
      if (!still) _controller.repeat();
    } else if (still) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _t =>
      _controller.value * (widget.waiting ? _waitMs : _introMs).toDouble();

  double _seg(num start, num duration, [Curve curve = Curves.linear]) =>
      curve.transform(((_t - start) / duration).clamp(0.0, 1.0));

  /// 대기 모드에서 [slot] 점의 한 주기 안 위치(0–1).
  double _phase(int slot) {
    const stagger = _waitMs / 7;
    return ((_t - (slot - 1) * stagger) % _waitMs) / _waitMs;
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.waiting
        ? '카메라 연결 대기'
        : '${widget.model} 에서 C1–C7 읽는 중';
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => _content(),
        ),
      ),
    );
  }

  Widget _content() {
    // 눈금 고리(반지름 116)는 다이얼(104)보다 커서 상자를 그만큼 넓힌다.
    final ring = widget.size * 232 / 208;
    final spin = widget.waiting ? 1.0 : _seg(0, _spinMs, _spinCurve);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: ring,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (!widget.waiting) _ticks(ring),
              Opacity(
                opacity: widget.waiting ? 1 : _seg(0, _spinMs / 4),
                child: Transform.rotate(
                  angle: -150 * math.pi / 180 * (1 - spin),
                  child: CustomPaint(
                    size: Size.square(widget.size),
                    painter: BrandMarkPainter(
                      BrandMarkPlate.full,
                      dots: [for (var s = 1; s <= 7; s++) _dot(s)],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var s = 1; s <= 7; s++) ...[
                if (s > 1) const SizedBox(width: AppSpacing.lg),
                Text(
                  'C$s',
                  key: DialSpinLoader.labelKey(s),
                  style: TextStyle(
                    fontFamily: AppType.dialFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                    color: _labelColor(s),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (widget.model case final model?) ...[
          const SizedBox(height: AppSpacing.xl),
          Opacity(
            opacity: _seg(_modelAt, 300, AppMotion.ease),
            child: Text(
              model,
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
                color: AppColors.textMuted,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _ticks(double ring) {
    final p = _seg(0, _ticksMs);
    final opacity = p < 0.3
        ? p / 0.3
        : p < 0.8
        ? 1.0
        : 1 - (p - 0.8) / 0.2;
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: 80 * math.pi / 180 * (1 - AppMotion.ease.transform(p)),
        child: CustomPaint(
          size: Size.square(ring),
          painter: const _TicksPainter(),
        ),
      ),
    );
  }

  /// [slot] 점의 지금 색과 크기. 켜지는 순간 빨갛게 커졌다가 제 색으로 돌아온다.
  ({Color color, double scale}) _dot(int slot) {
    final base = slot == 1 ? AppColors.accent : AppColors.text;
    if (widget.waiting) {
      final k = _phase(slot);
      if (k < 0.10) return _flash(base, k / 0.10);
      if (k < 0.26) return _flash(base, 1 - (k - 0.10) / 0.16);
      return (color: base, scale: 1);
    }
    final start = _dotStart + (slot - 1) * _dotStep;
    if (_t < start) return (color: base.withValues(alpha: 0), scale: 1);
    final k = _seg(start, _dotMs);
    if (k < 0.35) return _flash(base, k / 0.35);
    return _flash(base, 1 - AppMotion.ease.transform((k - 0.35) / 0.65));
  }

  ({Color color, double scale}) _flash(Color base, double t) =>
      (color: Color.lerp(base, AppColors.accent, t)!, scale: 1 + 0.8 * t);

  Color _labelColor(int slot) {
    final double on;
    if (widget.waiting) {
      final k = _phase(slot);
      on = k < 0.10
          ? k / 0.10
          : k < 0.26
          ? 1 - (k - 0.10) / 0.16
          : 0;
    } else {
      on = _seg(_dotStart + (slot - 1) * _dotStep + _labelDelay, _labelMs);
    }
    if (on <= 0) return AppColors.faint;
    if (on >= 1) return AppColors.text;
    return Color.lerp(AppColors.faint, AppColors.text, on)!;
  }
}

/// 다이얼 눈금 고리: 반지름 116 원 위의 짧은 눈금(232 격자, 굵기 4, 간격 8.5).
class _TicksPainter extends CustomPainter {
  const _TicksPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 232;
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = AppColors.textDim
      ..strokeWidth = 1.5 * s;
    const count = 86;
    for (var i = 0; i < count; i++) {
      final a = 2 * math.pi * i / count;
      final dir = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(
        center + dir * (114 * s),
        center + dir * (118 * s),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_TicksPainter old) => false;
}
