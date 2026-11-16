import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 첫 점이 켜지는 때와 점 사이 간격(ms).
const _dotStart = 320;
const _dotStep = 120;
const _dotMs = 720;

/// 저장했음을 알리는 팝업. 위 실버 판에 [big](슬롯 번호, 세트 이름, 레시피 버전)을 크게,
/// 가운데 C1–C7 홈의 점 7개 중 [slots] 에 해당하는 점을 C1 쪽부터 차례로 켜고([sweep] 이면 전부),
/// 아래에 [names] 와 [done] 문구를 보인다. 잠시 뒤 저절로 닫히고, 누르면 바로 닫힌다.
///
/// [sans] 면 [big] 을 본문 글꼴로(세트 이름처럼 한글일 때), 아니면 각인 글꼴로 쓴다.
void showSavePopup(
  BuildContext context, {
  required String big,
  List<int> slots = const [],
  List<String> names = const [],
  bool sweep = false,
  bool sans = false,
  String done = '저장',
}) {
  final lit = sweep ? const [1, 2, 3, 4, 5, 6, 7] : slots;
  _show(
    context,
    SavePopup(
      big: big,
      sans: sans,
      lit: lit,
      slots: slots,
      names: names,
      done: done,
      stay: Duration(milliseconds: 2000 + lit.length * _dotStep),
    ),
  );
}

/// 저장하지 못했음을 알리는 팝업. [slot] 의 점은 켜지지 않고 빈 빨간 고리만 남으며 카드가 흔들린다.
/// [reason] 은 무엇이 왜 안 됐는지, [onRetry] 가 있으면 다시 시도 단추를 둔다.
/// Stays until closed with its own buttons, so the reason is not missed.
void showSaveFailure(
  BuildContext context, {
  required String big,
  int? slot,
  String? name,
  required String reason,
  VoidCallback? onRetry,
}) {
  _show(
    context,
    SavePopup.failure(
      big: big,
      failedSlot: slot,
      names: [?name],
      reason: reason,
      onRetry: onRetry,
    ),
  );
}

void _show(BuildContext context, SavePopup popup) {
  // Phones answer a save in the hand too; desktops ignore this.
  unawaited(
    popup.failed ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact(),
  );
  unawaited(
    showGeneralDialog<void>(
      context: context,
      barrierColor: const Color(0x80000000),
      transitionDuration: AppMotion.of(context, AppMotion.fade),
      pageBuilder: (context, _, _) => popup,
      transitionBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

/// The whole screen [showSavePopup] and [showSaveFailure] put up. A save
/// closes on any tap; a failure only with its buttons.
class SavePopup extends StatefulWidget {
  const SavePopup({
    super.key,
    required this.big,
    required this.lit,
    required this.slots,
    required this.names,
    required this.done,
    required this.stay,
    this.sans = false,
  }) : failedSlot = null,
       reason = null,
       onRetry = null;

  const SavePopup.failure({
    super.key,
    required this.big,
    required this.failedSlot,
    required this.names,
    required String this.reason,
    this.onRetry,
  }) : lit = const [],
       slots = const [],
       done = null,
       sans = false,
       stay = Duration.zero;

  final String big;
  final bool sans;
  final List<int> lit;
  final List<int> slots;
  final List<String> names;
  final String? done;
  final Duration stay;
  final int? failedSlot;
  final String? reason;
  final VoidCallback? onRetry;

  bool get failed => reason != null;

  @override
  State<SavePopup> createState() => _SavePopupState();
}

class _SavePopupState extends State<SavePopup> with TickerProviderStateMixin {
  late final int _settled =
      _dotStart + math.max(0, widget.lit.length - 1) * _dotStep + 260;

  /// 마지막 점이 다 켜지고(점마다 [_dotMs]) 완료 문구가 나올 때까지.
  late final int _total = widget.failed
      ? 960
      : math.max(
          _settled + 400,
          _dotStart + math.max(0, widget.lit.length - 1) * _dotStep + _dotMs,
        );
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _total),
  );

  /// 보이는 시간. 움직임 줄이기와 상관없이 같은 시간 동안 머문다. Timer 대신 컨트롤러로 재서
  /// 화면이 닫히면 함께 멈춘다.
  late final _stay = AnimationController(
    vsync: this,
    duration: widget.stay,
    animationBehavior: AnimationBehavior.preserve,
  );
  var _started = false;
  var _closed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (AppMotion.of(context, AppMotion.fade) == Duration.zero) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
    if (!widget.failed) _stay.forward().whenComplete(_close);
  }

  @override
  void dispose() {
    _closed = true;
    _stay.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 팝업 자신의 경로만 닫는다. 위에 다른 화면이 올라와 있으면 그 화면은 두고 팝업만 뺀다.
  void _close() {
    if (_closed || !mounted) return;
    final route = ModalRoute.of(context);
    if (route == null) return;
    _closed = true;
    if (route.isCurrent) {
      Navigator.of(context).pop();
    } else if (route.isActive) {
      Navigator.of(context).removeRoute(route);
    }
  }

  void _retry() {
    _close();
    widget.onRetry?.call();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final width = math.min(screen.width - 32, 300.0);
    _maxHeight = screen.height - 32;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.failed ? null : _close,
      // 대화상자 경로에는 Material 이 없어 글자 기본 모양을 여기서 준다.
      child: Material(
        type: MaterialType.transparency,
        child: Center(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => _card(width),
          ),
        ),
      ),
    );
  }

  /// 지난 시간(ms) 기준으로 [start] 부터 [duration] 동안의 진행(0–1).
  double _seg(num start, num duration, [Curve curve = Curves.linear]) {
    final t = _controller.value * _total;
    return curve.transform(((t - start) / duration).clamp(0.0, 1.0));
  }

  Widget _card(double width) {
    final appear = _seg(0, 460, AppMotion.spring);
    final shake = widget.failed ? _shakeOffset(_seg(520, 420)) : 0.0;
    final slide = 1 - _seg(0, 420, AppMotion.ease);
    final label = widget.failed
        ? [widget.big, ...widget.names, '저장 못 함', widget.reason].join(' ')
        : [widget.big, ...widget.names, widget.done].join(' ');
    return Transform.translate(
      offset: Offset(shake, 0),
      child: Transform.scale(
        scale: 0.9 + 0.1 * appear,
        child: Opacity(
          opacity: _seg(0, 200),
          child: Semantics(
            container: true,
            liveRegion: true,
            label: label,
            child: Container(
              width: width,
              // 이름이 많거나 글자를 키워 화면보다 길면 아래 본문을 밀어 본다.
              constraints: BoxConstraints(maxHeight: _maxHeight),
              decoration: BoxDecoration(
                color: AppColors.surfaceRaised,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: AppColors.line),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0xA6000000),
                    blurRadius: 64,
                    offset: Offset(0, 24),
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Transform.translate(
                        offset: Offset(0, -18 * slide),
                        child: ExcludeSemantics(child: _plate()),
                      ),
                      Flexible(
                        child: Transform.translate(
                          offset: Offset(0, 18 * slide),
                          child: SingleChildScrollView(child: _body()),
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: AppSpacing.lg,
                    right: AppSpacing.lg,
                    top: _plateHeight - _grooveHeight / 2,
                    height: _grooveHeight,
                    child: ExcludeSemantics(child: _groove()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  var _maxHeight = double.infinity;
  static const _plateHeight = 96.0;
  static const _grooveHeight = 18.0;

  Widget _plate() {
    final style = widget.sans
        ? const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.plateText,
          )
        : TextStyle(
            fontFamily: AppType.dialFamily,
            fontSize: widget.big.length <= 4 ? 48 : 30,
            fontWeight: FontWeight.w700,
            letterSpacing: 1,
            height: 1,
            color: AppColors.plateText,
          );
    return Container(
      height: _plateHeight,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      alignment: Alignment.center,
      decoration: const BoxDecoration(gradient: AppDecor.plate),
      child: Text(
        widget.big,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _groove() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: const [
          BoxShadow(
            color: Color(0xCC000000),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var slot = 1; slot <= 7; slot++)
            SavePopupDot(
              key: SavePopupDot.keyOf(slot),
              lit: widget.lit.contains(slot),
              failed: widget.failedSlot == slot,
              progress: widget.lit.contains(slot)
                  ? _seg(
                      _dotStart + widget.lit.indexOf(slot) * _dotStep,
                      _dotMs,
                    )
                  : 0,
            ),
        ],
      ),
    );
  }

  Widget _body() {
    final many = widget.names.length > 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < widget.names.length; i++)
            _appear(
              _seg(widget.failed ? 0 : _dotStart + i * _dotStep, 260),
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: ExcludeSemantics(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      if (many && i < widget.slots.length) ...[
                        Text(
                          'C${widget.slots[i]}',
                          style: const TextStyle(
                            fontFamily: AppType.dialFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                      Flexible(
                        child: Text(
                          widget.names[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (widget.failed) ..._failure() else _done(),
        ],
      ),
    );
  }

  Widget _done() {
    final at = _seg(_settled, 220);
    return _appear(
      at,
      ExcludeSemantics(
        child: Row(
          children: [
            Transform.scale(
              scale: 0.4 + 0.6 * _seg(_settled, 320, AppMotion.ease),
              child: const Icon(
                AppIcons.check,
                size: 18,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              widget.done ?? '',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _failure() => [
    const ExcludeSemantics(
      child: Row(
        children: [
          Icon(AppIcons.warningCircle, size: 16, color: AppColors.accent),
          SizedBox(width: AppSpacing.sm),
          Text(
            '저장 못 함',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.accent,
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: AppSpacing.sm),
    ExcludeSemantics(
      child: Text(
        widget.reason ?? '',
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSpacing.sm,
        children: [
          TextButton(
            onPressed: _close,
            autofocus: widget.onRetry == null,
            child: const Text('닫기'),
          ),
          if (widget.onRetry != null)
            FilledButton(
              onPressed: _retry,
              autofocus: true,
              child: const Text('다시 시도'),
            ),
        ],
      ),
    ),
  ];

  Widget _appear(double t, Widget child) => Opacity(
    opacity: t,
    child: Transform.translate(offset: Offset(0, 4 * (1 - t)), child: child),
  );

  /// 흔들림: 0, -4, 4, -3, 2, 0 (px).
  static double _shakeOffset(double t) {
    const keys = [0.0, -4.0, 4.0, -3.0, 2.0, 0.0];
    final x = t * (keys.length - 1);
    final i = x.floor().clamp(0, keys.length - 2);
    return lerpDouble(keys[i], keys[i + 1], x - i)!;
  }
}

/// 저장 팝업 홈의 점 하나. [lit] 이면 [progress] 에 따라 커졌다 자리 잡으며 빨갛게 켜지고,
/// [failed] 면 빈 빨간 고리로 남는다.
class SavePopupDot extends StatelessWidget {
  const SavePopupDot({
    super.key,
    required this.lit,
    this.failed = false,
    this.progress = 1,
  });

  /// 슬롯 번호(1부터)의 점. 시험에서 찾는다.
  static ValueKey<String> keyOf(int slot) => ValueKey('save-popup-dot-$slot');

  final bool lit;
  final bool failed;
  final double progress;

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return Container(
        width: 9,
        height: 9,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.accent, width: 2),
        ),
      );
    }
    final on = lit ? math.min(progress / 0.4, 1.0) : 0.0;
    final scale = !lit
        ? 1.0
        : progress < 0.4
        ? lerpDouble(1, 2.1, progress / 0.4)!
        : lerpDouble(
            2.1,
            1.35,
            AppMotion.ease.transform((progress - 0.4) / 0.6),
          )!;
    return Transform.scale(
      scale: scale,
      child: Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(const Color(0xFF4A4845), AppColors.accent, on),
          boxShadow: [
            if (on > 0)
              BoxShadow(
                color: AppColors.accent.withValues(alpha: 0.85 * on),
                blurRadius: 10,
                spreadRadius: 2 * on,
              ),
          ],
        ),
      ),
    );
  }
}
