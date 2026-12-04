import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_geometry.dart';
import 'package:recipe_slot_manager/design/dial_knob_painter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/util/step_value.dart';

/// Silver dial knob modeled after the X-T5 shutter dial, where the value at
/// the 9 o'clock index is the active setting.
///
/// Slide on the knob to turn it (up or right raises the value). Supports mouse
/// wheel, trackpad, arrow keys, tapping the readout for direct input, and
/// pressing the center cap to restore [resetValue]. The parent widget owns
/// [value] and receives updates via [onChanged].
class DialKnob extends StatefulWidget {
  const DialKnob({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.onChanged,
    this.format = formatSigned,
    this.resetValue = 0,
    this.glintDelay = Duration.zero,
    this.unset = false,
    this.onReset,
    this.beside = false,
  });

  /// Nothing is set yet: [value] is only where the knob rests, the value
  /// reads "—", and any touch (also the centre) reports a value.
  final bool unset;

  /// Replaces going back to [resetValue] from the centre button (a recipe's
  /// dial clears to keep the camera's value).
  final VoidCallback? onReset;

  /// The value sits left of the knob instead of under it, with no name
  /// above. For an editor opened under the row that already names it.
  final bool beside;

  /// 판 영역과 가운데 단추. 시험에서 찾는다.
  static const knobKey = ValueKey('dial-knob');
  static const resetKey = ValueKey('dial-knob-reset');

  /// 휠·트랙패드가 이만큼(논리 픽셀) 굴러갈 때마다 한 칸.
  static const scrollPerStep = 8.0;

  final String label;
  final double value;
  final double min;
  final double max;
  final double step;
  final ValueChanged<double> onChanged;
  final String Function(double) format;
  final double resetValue;

  /// 빛줄기가 지나가는 시점을 다이얼마다 엇갈리게 한다.
  final Duration glintDelay;

  @override
  State<DialKnob> createState() => _DialKnobState();
}

class _DialKnobState extends State<DialKnob>
    with SingleTickerProviderStateMixin {
  /// 빛줄기가 한 번 지나가는 시간과, 다음 빛줄기까지 쉬는 시간.
  static const _glintSweep = Duration(milliseconds: 1350);
  static const _glintPause = Duration(milliseconds: 3150);

  final _focus = FocusNode();
  late final _glint = AnimationController(vsync: this, duration: _glintSweep)
    ..addStatusListener((status) {
      if (status == AnimationStatus.completed) _scheduleGlint(_glintPause);
    });
  Timer? _glintTimer;
  var _animate = true;
  final _input = TextEditingController();
  var _editing = false;

  /// 편집을 시작할 때 채운 글자. 고치지 않고 끝내면 값을 내보내지 않는다(편집 중 휠로 바뀐
  /// 값을 옛 글자로 되돌리지 않도록).
  var _editStart = '';
  var _dragging = false;
  var _scrolled = 0.0;

  /// How many degrees the finger turns for one degree of the disc.
  static const _fingerPerDisc = 1.5;

  /// Degrees the finger has turned the disc that are not a whole step yet.
  var _turned = 0.0;

  /// Two-finger trackpad pans read like the wheel, not like a finger slide.
  var _trackpad = false;

  DialGeometry get _geometry =>
      DialGeometry(min: widget.min, max: widget.max, step: widget.step);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final animate = !MediaQuery.disableAnimationsOf(context);
    if (animate == _animate && (_glintTimer != null || _glint.isAnimating)) {
      return;
    }
    _animate = animate;
    _glintTimer?.cancel();
    _glint.reset();
    if (animate) _scheduleGlint(_glintPause + widget.glintDelay);
  }

  /// 쉬는 동안은 그릴 것이 없도록 끝없이 도는 애니메이션 대신 타이머로 다음 빛줄기를 연다.
  void _scheduleGlint(Duration after) {
    _glintTimer?.cancel();
    _glintTimer = Timer(after, () {
      if (mounted && _animate) _glint.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _glintTimer?.cancel();
    _glint.dispose();
    _focus.dispose();
    _input.dispose();
    super.dispose();
  }

  void _emit(double value) {
    final snapped = _geometry.snap(value);
    if (snapped != widget.value || widget.unset) widget.onChanged(snapped);
  }

  void _nudge(int steps) => _emit(widget.value + steps * widget.step);

  // ---- 끌기 ----

  void _startTurn(DragStartDetails details) {
    _trackpad = details.kind == PointerDeviceKind.trackpad;
    _scrolled = 0;
    _turned = 0;
    setState(() => _dragging = true);
  }

  /// A finger or mouse grabs the disc and turns it like a real dial: the
  /// disc turns the way the finger goes round the centre, so a slide down on
  /// the left lowers the value and on the right raises it (clockwise raises).
  /// The finger turns [_fingerPerDisc] times as far as the disc, so a small
  /// slip does not change a step.
  void _updateTurn(DragUpdateDetails details) {
    if (_trackpad) return _scroll(_dominant(details.delta));
    final now = details.localPosition - DialKnobMetrics.center;
    final before = now - details.delta;
    // Over the centre cap a small slide is a huge angle; let it pass.
    final cap = _ResetButton.hitSizeOf(context) / 2;
    if (before.distance < cap || now.distance < cap) return;
    var turned = now.direction - before.direction;
    if (turned > math.pi) turned -= 2 * math.pi;
    if (turned < -math.pi) turned += 2 * math.pi;
    _turned += turned * 180 / math.pi;
    final perStep = widget.step * _geometry.degreesPerUnit * _fingerPerDisc;
    final steps = (_turned / perStep).truncate();
    if (steps == 0) return;
    _turned -= steps * perStep;
    // Turning on past an end piles up nothing, so turning back moves at once.
    final to = widget.value + steps * widget.step;
    if (to <= widget.min || to >= widget.max) _turned = 0;
    _nudge(steps);
  }

  void _endTurn([Object? _]) => setState(() => _dragging = false);

  static double _dominant(Offset delta) =>
      delta.dx.abs() > delta.dy.abs() ? delta.dx : delta.dy;

  // ---- 휠·키 ----

  void _scroll(double amount) {
    _scrolled += amount;
    final steps = (_scrolled / DialKnob.scrollPerStep).truncate();
    if (steps == 0) return;
    _scrolled -= steps * DialKnob.scrollPerStep;
    _nudge(steps);
  }

  void _onPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // 노브가 휠을 맡아 바깥 목록이 함께 스크롤되지 않게 한다.
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (e) => _scroll(_dominant((e as PointerScrollEvent).scrollDelta)),
    );
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight || LogicalKeyboardKey.arrowUp:
        _nudge(1);
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowDown:
        _nudge(-1);
      case LogicalKeyboardKey.home:
        _emit(widget.min);
      case LogicalKeyboardKey.end:
        _emit(widget.max);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  // ---- 직접 입력 ----

  void _startEditing() {
    _input.text = _editStart = _engrave(widget.format(widget.value));
    _input.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _input.text.length,
    );
    setState(() => _editing = true);
  }

  void _commit() {
    if (!_editing) return;
    setState(() => _editing = false);
    if (_input.text == _editStart) return;
    final parsed = double.tryParse(
      _input.text.trim().replaceAll('−', '-').replaceAll('+', ''),
    );
    // NaN 은 clamp 에서 최댓값이 되므로 받지 않는다.
    if (parsed != null && parsed.isFinite) _emit(parsed);
  }

  /// 키보드로 포커스가 왔을 때만 링을 보인다. 끌기도 포커스를 잡으므로 터치·마우스 때는 숨긴다.
  bool get _showFocus =>
      _focus.hasFocus &&
      FocusManager.instance.highlightMode == FocusHighlightMode.traditional;

  /// 눈금과 값의 빼기 기호를 각인처럼 수학 기호(−)로 보인다.
  static String _engrave(String text) => text.replaceFirst('-', '−');

  @override
  Widget build(BuildContext context) {
    final value = SizedBox(
      height: 42,
      child: _editing ? _valueField() : _valueButton(),
    );
    if (widget.beside) {
      return Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                value,
                // The ends of the scale, like the engraving's limits.
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.md),
                  child: Text(
                    '${_engrave(widget.format(widget.min))} – '
                    '${_engrave(widget.format(widget.max))}',
                    style: AppType.label.copyWith(
                      fontFamily: AppType.dialFamily,
                    ),
                  ),
                ),
              ],
            ),
          ),
          _knob(),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 이름은 노브 슬라이더가 읽어 주므로 따로 읽지 않는다.
        ExcludeSemantics(
          child: SizedBox(
            width: DialKnobMetrics.boxSize.width,
            // 긴 이름(HIGH ISO NR)은 노브 폭에 맞춰 줄인다.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(widget.label.toUpperCase(), style: AppType.dialLabel),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        _knob(),
        const SizedBox(height: AppSpacing.sm),
        value,
      ],
    );
  }

  Widget _knob() {
    final geometry = _geometry;
    final text = _engrave(widget.format(widget.value));
    String? near(int steps) {
      final v = geometry.snap(widget.value + steps * widget.step);
      return v == widget.value ? null : _engrave(widget.format(v));
    }

    final labels = [
      for (final v in geometry.labelValues(radius: DialKnobMetrics.labelRadius))
        (value: v, text: _engrave(widget.format(v))),
    ];
    const discSize = Size.square(DialKnobMetrics.radius * 2);
    const discOffset = Offset(DialKnobMetrics.indexGutter, DialKnobMetrics.top);

    final up = near(1);
    final down = near(-1);
    final hit = _ResetButton.hitSizeOf(context);
    return Semantics(
      key: DialKnob.knobKey,
      container: true,
      slider: true,
      focusable: true,
      label: widget.label,
      value: text,
      // 끝 값에서는 그 방향으로 갈 값이 없으므로 동작도 빼야 한다.
      increasedValue: up,
      decreasedValue: down,
      onIncrease: up == null ? null : () => _nudge(1),
      onDecrease: down == null ? null : () => _nudge(-1),
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _onKey,
        onFocusChange: (_) => setState(() {}),
        child: Listener(
          onPointerSignal: _onPointerSignal,
          child: RawGestureDetector(
            gestures: {
              _KnobPanRecognizer:
                  GestureRecognizerFactoryWithHandlers<_KnobPanRecognizer>(
                    _KnobPanRecognizer.new,
                    (r) => r
                      ..resetRadius = hit / 2
                      ..onDown = ((_) => _focus.requestFocus())
                      ..onStart = _startTurn
                      ..onUpdate = _updateTurn
                      ..onEnd = _endTurn
                      ..onCancel = _endTurn,
                  ),
            },
            child: SizedBox.fromSize(
              size: DialKnobMetrics.boxSize,
              child: Stack(
                children: [
                  // 빛줄기가 매 프레임 다시 그리는 범위를 판 면으로 묶는다.
                  Positioned.fromRect(
                    rect: discOffset & discSize,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: DialFacePainter(glint: _glint),
                      ),
                    ),
                  ),
                  if (_showFocus)
                    Positioned.fromRect(
                      rect: (discOffset & discSize).inflate(3),
                      child: const IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.fromBorderSide(
                              BorderSide(color: AppColors.plate, width: 2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned.fromRect(
                    rect: discOffset & discSize,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: geometry.discRotation(widget.value)),
                      duration: AppMotion.of(
                        context,
                        _dragging ? AppMotion.stagger : AppMotion.move,
                      ),
                      curve: AppMotion.ease,
                      builder: (context, degrees, child) => Transform.rotate(
                        angle: degrees * math.pi / 180,
                        child: child,
                      ),
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: DialMarksPainter(
                            geometry: geometry,
                            ticks: geometry.ticks(
                              radius: DialKnobMetrics.labelRadius,
                            ),
                            labels: labels,
                            labelStyle: AppType.dialLabel.copyWith(
                              fontSize: 14,
                              letterSpacing: 0,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: DialKnobMetrics.center.dx - hit / 2,
                    top: DialKnobMetrics.center.dy - hit / 2,
                    child: _ResetButton(
                      size: hit,
                      label: widget.label,
                      onPressed:
                          widget.onReset ?? () => _emit(widget.resetValue),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: DialKnobMetrics.center.dy - 1.5,
                    child: Container(
                      width: 11,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.accent,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _valueButton() => TextButton(
    onPressed: _startEditing,
    style: TextButton.styleFrom(
      foregroundColor: AppColors.text,
      minimumSize: const Size(64, 42),
      // 42 높이 칸 안에 28px 값이 잘리지 않도록 세로 여백을 두지 않는다.
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      shape: const RoundedRectangleBorder(),
    ),
    child: Text(
      widget.unset ? '—' : _engrave(widget.format(widget.value)),
      style: AppType.dialValue.copyWith(
        // Solid: dashes under a single digit read as a rendering fault.
        decoration: TextDecoration.underline,
        decorationColor: AppColors.faint,
      ),
    ),
  );

  Widget _valueField() => SizedBox(
    width: 92,
    child: CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            setState(() => _editing = false),
      },
      child: TextField(
        controller: _input,
        autofocus: true,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(
          signed: true,
          decimal: true,
        ),
        textInputAction: TextInputAction.done,
        style: AppType.dialValue.copyWith(fontSize: 24),
        decoration: const InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.symmetric(vertical: 6),
        ),
        onSubmitted: (_) => _commit(),
        onTapOutside: (_) => _commit(),
      ),
    ),
  );
}

/// 가운데 단추. 다이얼 면과 홈으로 나뉜 오목한 단추이며, 누르면 초기값.
class _ResetButton extends StatefulWidget {
  const _ResetButton({
    required this.size,
    required this.label,
    required this.onPressed,
  });

  /// The tap area, wider than the cap: a full touch target on phones.
  static double hitSizeOf(BuildContext context) =>
      AppBreakpoints.isCompact(context)
      ? AppControl.touchMin
      : AppControl.desktopHeight;

  static const _capSize = 18.0;

  final double size;
  final String label;
  final VoidCallback onPressed;

  @override
  State<_ResetButton> createState() => _ResetButtonState();
}

class _ResetButtonState extends State<_ResetButton> {
  var _hover = false;
  var _pressed = false;

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter ||
          LogicalKeyboardKey.space:
        widget.onPressed();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '${widget.label} 기본값으로',
      child: FocusRing(
        radius: AppRadius.pill,
        child: Focus(
          onKeyEvent: _onKey,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hover = true),
            onExit: (_) => setState(() => _hover = false),
            child: GestureDetector(
              key: DialKnob.resetKey,
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => setState(() => _pressed = true),
              onTapCancel: () => setState(() => _pressed = false),
              onTapUp: (_) => setState(() => _pressed = false),
              onTap: widget.onPressed,
              child: SizedBox.square(
                dimension: widget.size,
                child: Center(
                  child: AnimatedScale(
                    scale: _pressed ? 0.85 : 1,
                    duration: AppMotion.of(context, AppMotion.press),
                    curve: AppMotion.ease,
                    child: Container(
                      width: _ResetButton._capSize,
                      height: _ResetButton._capSize,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const RadialGradient(
                          center: Alignment(0, 0.3),
                          colors: [
                            Color(0xFFFFFFFF),
                            Color(0xFFDCDDDE),
                            Color(0xFFB9BBBD),
                          ],
                          stops: [0, 0.55, 1],
                        ),
                        boxShadow: [
                          const BoxShadow(
                            color: Color(0xFF8A8C8E),
                            spreadRadius: 1,
                          ),
                          const BoxShadow(
                            color: Color(0xFFF4F4F4),
                            spreadRadius: 2.5,
                          ),
                          if (_hover)
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.45),
                              spreadRadius: 4.5,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 노브 위에서 시작한 끌기를 바로 맡는다. 바깥 목록의 세로 스크롤보다 먼저 이겨야 위아래로
/// 밀어 돌릴 수 있다. 가운데 단추 위에서 시작하면 맡지 않아 단추가 눌린다.
class _KnobPanRecognizer extends PanGestureRecognizer {
  _KnobPanRecognizer() : super(supportedDevices: null);

  /// Drags that start this close to the centre are left to the reset button.
  double resetRadius = 0;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    final fromCenter = (event.localPosition - DialKnobMetrics.center).distance;
    if (fromCenter > resetRadius) {
      resolvePointer(event.pointer, GestureDisposition.accepted);
    }
  }

  @override
  void addAllowedPointerPanZoom(PointerPanZoomStartEvent event) {
    super.addAllowedPointerPanZoom(event);
    resolvePointer(event.pointer, GestureDisposition.accepted);
  }
}
