import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 카메라에서 C1–C7 을 읽는 동안 보이는 다이얼 회전 로딩.
///
/// 마크가 다이얼을 돌려 맞추듯 돌아 들어와 눈금에서 멈추고, C1부터 C7까지 점이 차례로 켜진 뒤
/// [model] 이 나타난다. 들어오는 움직임은 한 번(약 2.1초)이고, 그 뒤 읽기가 끝날 때까지 켜진 채
/// 멈춰 있다. [DialSpinLoader.waiting] 은 카메라가 없을 때로, 점이 C1부터 C7까지 천천히 계속
/// 돈다. 움직임 줄이기면 움직이지 않고 끝난 모습(대기는 꺼진 모습)으로 둔다.
class DialSpinLoader extends StatefulWidget {
  const DialSpinLoader({super.key, required String this.model, this.size = 144})
    : waiting = false,
      intro = false,
      startAt = Duration.zero,
      markKey = null,
      showMark = true;

  const DialSpinLoader.waiting({super.key, this.size = 144})
    : model = null,
      waiting = true,
      intro = false,
      startAt = Duration.zero,
      markKey = null,
      showMark = true;

  /// The app opening: the same turn-in and C1–C7 dots, with no camera named.
  /// [startAt] picks it up that far in (the start screen handing over to
  /// the app); without [showMark] the mark is left out, for the mark flying
  /// off on its own ([markKey] finds where it was).
  const DialSpinLoader.intro({
    super.key,
    this.size = 144,
    this.startAt = Duration.zero,
    this.markKey,
    this.showMark = true,
  }) : model = null,
       waiting = false,
       intro = true;

  /// How long the turn-in and the seven dots take.
  static const introLength = Duration(milliseconds: _modelAt);

  /// When the opening has played out, the last dot settled included.
  static const introEnd = Duration(milliseconds: _introMs);

  /// When the mark has turned in and stopped (the dots come after).
  static const settled = Duration(milliseconds: _spinMs);

  final Duration startAt;
  final Key? markKey;
  final bool showMark;

  /// The opening's dot for [slot] (1–7) at [ms] in: unseen before its turn,
  /// then red and large for a moment, then its own colour.
  static ({Color color, double scale}) introDot(int slot, double ms) {
    final base = slot == 1 ? AppColors.accent : AppColors.text;
    final start = _dotStart + (slot - 1) * _dotStep;
    if (ms < start) return (color: base.withValues(alpha: 0), scale: 1);
    final k = ((ms - start) / _dotMs).clamp(0.0, 1.0);
    final t = k < 0.35
        ? AppMotion.ease.transform(k / 0.35)
        : 1 - AppMotion.ease.transform((k - 0.35) / 0.65);
    return (color: Color.lerp(base, AppColors.accent, t)!, scale: 1 + 0.8 * t);
  }

  /// 읽는 카메라 기종(X-T5). 대기면 null.
  final String? model;
  final bool waiting;
  final bool intro;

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

/// 대기 모드에서 점 사이 시차. C7 뒤에 한 박자 쉬고 C1 으로 돌아간다.
const _waitStagger = _waitMs / 8;

/// 돌아 들어올 때 살짝 지나쳤다 멈추는 곡선.
const _spinCurve = Cubic(0.2, 0.85, 0.25, 1.12);

/// 대기 모드 점이 켜졌다 꺼지는 곡선.
const _waitCurve = Cubic(0.65, 0, 0.35, 1);

const _labelStyle = TextStyle(
  fontFamily: AppType.dialFamily,
  fontSize: 14,
  fontWeight: FontWeight.w700,
  letterSpacing: 0.4,
);

const _cameraStyle = TextStyle(
  fontFamily: AppType.dialFamily,
  fontSize: 18,
  fontWeight: FontWeight.w600,
  letterSpacing: 1,
  color: AppColors.textMuted,
);

class _DialSpinLoaderState extends State<DialSpinLoader>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this)
    ..addListener(_onTick);
  bool? _still;

  int get _length => widget.waiting ? _waitMs : _introMs;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = AppMotion.of(context, AppMotion.fade) == Duration.zero;
    if (still == _still) return;
    _still = still;
    _start();
  }

  @override
  void didUpdateWidget(DialSpinLoader old) {
    super.didUpdateWidget(old);
    if (old.waiting != widget.waiting || old.model != widget.model) _start();
  }

  /// 지금 모드와 움직임 줄이기 설정에 맞춰 처음부터 다시 움직이거나 멈춘다.
  void _start() {
    _looped = false;
    _last = 0;
    _controller
      ..stop()
      ..duration = Duration(milliseconds: _length);
    if (_still ?? false) {
      _controller.value = widget.waiting ? 0 : 1;
    } else if (widget.waiting) {
      _controller.repeat();
    } else {
      _controller.forward(
        from: (widget.startAt.inMilliseconds / _length).clamp(0.0, 1.0),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _t => _controller.value * _length;

  double _seg(num start, num duration, [Curve curve = Curves.linear]) =>
      curve.transform(((_t - start) / duration).clamp(0.0, 1.0));

  /// 대기 모드에서 [slot] 점의 한 주기 안 위치(0–1). 첫 바퀴에서 차례가 오기 전이면 null.
  double? _phase(int slot) {
    if (_still ?? false) return null;
    final t = _t - (slot - 1) * _waitStagger;
    if (t < 0 && !_looped) return null;
    return (t % _waitMs) / _waitMs;
  }

  /// 대기 반복이 한 바퀴 이상 돌았는지. 값이 처음으로 되돌아가면 켠다.
  var _looped = false;
  var _last = 0.0;

  void _onTick() {
    final value = _controller.value;
    if (value < _last) _looped = true;
    _last = value;
  }

  @override
  Widget build(BuildContext context) {
    final label = switch (widget) {
      DialSpinLoader(intro: true) => '여는 중',
      DialSpinLoader(waiting: true) => '카메라 연결 대기',
      _ => '${widget.model}에서 사용자 설정 불러오는 중',
    };
    return Semantics(
      container: true,
      liveRegion: true,
      label: label,
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => _content(),
          ),
        ),
      ),
    );
  }

  Widget _content() {
    // 눈금 고리(반지름 116)는 다이얼(104)보다 커서 상자를 그만큼 넓힌다.
    final ring = widget.size * 232 / 208;
    final waiting = widget.waiting;
    final spin = waiting ? 1.0 : _seg(0, _spinMs, _spinCurve);
    final model = widget.model;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: ring,
          child: Opacity(
            opacity: waiting ? 1 : _seg(0, _spinMs / 4, _spinCurve),
            child: Transform.rotate(
              angle: -150 * math.pi / 180 * (1 - spin),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (!waiting) _ticks(ring),
                  SizedBox.square(
                    key: widget.markKey,
                    dimension: widget.size,
                    child: !widget.showMark
                        ? null
                        : CustomPaint(
                            painter: BrandMarkPainter(
                              BrandMarkPlate.full,
                              dots: [for (var s = 1; s <= 7; s++) _dot(s)],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        // 좁은 폭에서는 이름 줄만 줄인다.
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
                  style: _labelStyle.copyWith(color: _labelColor(s)),
                ),
              ],
            ],
          ),
        ),
        if (!widget.intro) const SizedBox(height: AppSpacing.xl),
        if (widget.intro)
          const SizedBox.shrink()
        else if (model != null)
          Opacity(
            opacity: _seg(_modelAt, 300, AppMotion.ease),
            child: Text(model, style: _cameraStyle),
          )
        else
          Text(
            'USB',
            style: _cameraStyle.copyWith(
              color: AppColors.textMuted.withValues(alpha: 0.6),
            ),
          ),
        if (!waiting && !widget.intro) ...[
          const SizedBox(height: AppSpacing.xl),
          // Shown with the model so it reads as what this camera is doing.
          Opacity(
            opacity: _seg(_modelAt, 300, AppMotion.ease),
            child: const Column(
              spacing: AppSpacing.xs,
              children: [
                Text(
                  '사용자 설정 불러오는 중',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                Text(
                  'C1–C7 슬롯을 불러오고 있습니다',
                  style: TextStyle(fontSize: 14, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _ticks(double ring) {
    // 0–30% 나타나고 80–100% 사라진다. 구간마다 기본 곡선.
    final t = (_t / _ticksMs).clamp(0.0, 1.0);
    final opacity = t < 0.3
        ? AppMotion.ease.transform(t / 0.3)
        : t < 0.8
        ? 1.0
        : 1 - AppMotion.ease.transform((t - 0.8) / 0.2);
    return Opacity(
      opacity: opacity,
      child: Transform.rotate(
        angle: 80 * math.pi / 180 * (1 - AppMotion.ease.transform(t)),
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
      if (k == null) return (color: base, scale: 1);
      // 10% 에서 빨갛게 가장 크고, 크기는 26% 에, 색은 주기 끝까지 천천히 돌아온다.
      final color = k < 0.10
          ? Color.lerp(base, AppColors.accent, _waitCurve.transform(k / 0.10))!
          : Color.lerp(
              AppColors.accent,
              base,
              _waitCurve.transform((k - 0.10) / 0.90),
            )!;
      final scale = k < 0.10
          ? 1 + 0.8 * _waitCurve.transform(k / 0.10)
          : k < 0.26
          ? 1.8 - 0.8 * _waitCurve.transform((k - 0.10) / 0.16)
          : 1.0;
      return (color: color, scale: scale);
    }
    return DialSpinLoader.introDot(slot, _t);
  }

  Color _labelColor(int slot) {
    final double on;
    if (widget.waiting) {
      final k = _phase(slot);
      on = k == null
          ? 0
          : k < 0.10
          ? _waitCurve.transform(k / 0.10)
          : k < 0.26
          ? 1 - _waitCurve.transform((k - 0.10) / 0.16)
          : 0;
    } else {
      on = _seg(
        _dotStart + (slot - 1) * _dotStep + _labelDelay,
        _labelMs,
        AppMotion.ease,
      );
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
      ..color = AppColors.dialTick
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
