import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/motion/feedback.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 슬롯 칸 하나: 레시피가 들었는지와 칸에 보일 내용.
typedef SlotCell = ({bool filled, Widget child});

/// 로고의 슬롯을 세운 C1–C7 줄. 왼쪽 세로 줄의 점이 칸마다 맞춰지고, 레시피가 든 칸은 실버 점,
/// 빈 칸은 빈 원이다. [selected] 칸은 빨간 점과 칸 강조로 보이며, 바뀌면 이전 칸은 줄며 사라지고
/// 새 칸에서 점이 튀어나온다(물결 한 번).
class SlotColumn extends StatelessWidget {
  const SlotColumn({
    super.key,
    required this.slots,
    this.selected,
    this.onSelect,
    this.reveal = false,
  });

  static const rowHeight = 52.0;

  /// 칸 안 본문 글자 크기(이름 14, 필름 12).
  static const _contentFontSizes = [12.0, 14.0];

  /// 시스템 글자 크기를 키우면 칸 내용(두 줄)이 넘치지 않도록 칸도 키운다. Android 14 의
  /// 비선형 배율은 큰 크기를 덜 키우므로 52 자체를 배율에 넣으면 안 되고, 칸 안 글자 크기가
  /// 실제로 커지는 비율 가운데 큰 쪽을 쓴다. 점 줄과 칸 줄이 같은 값을 써야 점이 칸에 맞는다.
  static double rowHeightOf(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final factor = _contentFontSizes
        .map((size) => scaler.scale(size) / size)
        .reduce(math.max);
    return rowHeight * math.max(1, factor);
  }

  static const _trackWidth = 26.0;

  /// 슬롯 번호(1부터)의 빨간 점. 시험에서 찾는다.
  static ValueKey<String> dotKey(int slot) => ValueKey('slot-dot-$slot');

  final List<SlotCell> slots;

  /// 고른 슬롯 번호(1부터). null 이면 고른 칸이 없다.
  final int? selected;
  final ValueChanged<int>? onSelect;

  /// The rows come in as one wave when first shown (the camera tab, once
  /// the slots are read). The dot track stands still.
  final bool reveal;

  Widget _maybeReveal(int index, Widget row) =>
      reveal ? Reveal(index: index, blur: true, child: row) : row;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: _trackWidth,
          decoration: const BoxDecoration(
            color: AppColors.background,
            border: Border(
              left: BorderSide(color: AppColors.line),
              right: BorderSide(color: AppColors.line),
              bottom: BorderSide(color: AppColors.line),
            ),
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(_trackWidth / 2),
            ),
          ),
          child: Column(
            children: [
              for (var i = 0; i < slots.length; i++)
                _SlotDot(
                  slot: i + 1,
                  filled: slots[i].filled,
                  selected: selected == i + 1,
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < slots.length; i++)
                _maybeReveal(
                  i,
                  _SlotRow(
                    slot: i + 1,
                    selected: selected == i + 1,
                    first: i == 0,
                    onTap: onSelect == null ? null : () => onSelect!(i + 1),
                    child: slots[i].child,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SlotDot extends StatefulWidget {
  const _SlotDot({
    required this.slot,
    required this.filled,
    required this.selected,
  });

  final int slot;
  final bool filled;
  final bool selected;

  @override
  State<_SlotDot> createState() => _SlotDotState();
}

class _SlotDotState extends State<_SlotDot>
    with SingleTickerProviderStateMixin {
  /// 고른 순간 점에서 퍼지는 물결.
  late final _ripple = AnimationController(
    vsync: this,
    duration: AppMotion.move,
  );

  @override
  void didUpdateWidget(_SlotDot old) {
    super.didUpdateWidget(old);
    final still = AppMotion.of(context, AppMotion.move) == Duration.zero;
    if (widget.selected && !old.selected && !still) _ripple.forward(from: 0);
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: SlotColumn.rowHeightOf(context),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.filled ? AppColors.text : null,
              border: widget.filled
                  ? null
                  : Border.all(color: AppColors.faint, width: 1.5),
            ),
          ),
          AnimatedBuilder(
            animation: _ripple,
            builder: (context, _) => _ripple.isAnimating
                ? Transform.scale(
                    scale: 0.6 + 2.2 * _ripple.value,
                    child: Opacity(
                      opacity: 0.75 * (1 - _ripple.value),
                      child: Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.accent, width: 2),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          AnimatedScale(
            key: SlotColumn.dotKey(widget.slot),
            scale: widget.selected ? 1 : 0,
            duration: AppMotion.of(
              context,
              widget.selected ? AppMotion.move : AppMotion.press,
            ),
            curve: widget.selected ? AppMotion.spring : AppMotion.ease,
            child: Container(
              width: 14,
              height: 14,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accent,
                boxShadow: [
                  BoxShadow(color: AppColors.background, spreadRadius: 3),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.slot,
    required this.selected,
    required this.first,
    required this.onTap,
    required this.child,
  });

  final int slot;
  final bool selected;
  final bool first;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: FocusRing(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            height: SlotColumn.rowHeightOf(context),
            decoration: BoxDecoration(
              border: first
                  ? null
                  : const Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Stack(
              children: [
                // 고르면 칸 강조가 살짝 커졌다 자리 잡고, 왼쪽 막대가 펼쳐진다.
                Positioned.fill(
                  child: AnimatedOpacity(
                    opacity: selected ? 1 : 0,
                    duration: AppMotion.of(context, AppMotion.fade),
                    child: AnimatedScale(
                      scale: selected ? 1 : 0.94,
                      duration: AppMotion.of(context, AppMotion.move),
                      curve: AppMotion.ease,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceRaised,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  top: 10,
                  bottom: 10,
                  child: AnimatedScale(
                    scale: selected ? 1 : 0,
                    alignment: Alignment.center,
                    duration: AppMotion.of(context, AppMotion.move),
                    curve: AppMotion.ease,
                    child: Container(width: 4, color: AppColors.accent),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.md,
                    right: AppSpacing.sm,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 32,
                        child: Text(
                          'C$slot',
                          style: AppType.numeric.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? AppColors.text
                                : AppColors.textMuted,
                          ),
                        ),
                      ),
                      Expanded(child: child),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
