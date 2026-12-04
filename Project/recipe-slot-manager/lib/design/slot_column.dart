import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/motion/feedback.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// One slot: whether a recipe is in it, and what its row shows.
typedef SlotCell = ({bool filled, Widget child});

/// C1–C7 as the logo's slots, stood on end. The dots of the track at the
/// left line up with the rows: a silver dot for a slot with a recipe, an
/// empty ring for an empty one. The [selected] row shows a red dot and a
/// lit row; on a change the old dot shrinks away and the new one pops out
/// (one ripple).
///
/// The dots also tell what the camera is doing (decided A3, 2026-12-03):
/// a red ring round a slot in [pending] (changed, not written yet; no
/// blink), the red dot blinking like a record lamp on [writing], and one
/// ripple when a slot enters [done].
class SlotColumn extends StatelessWidget {
  const SlotColumn({
    super.key,
    required this.slots,
    this.selected,
    this.onSelect,
    this.reveal = false,
    this.cards = false,
    this.pending = const {},
    this.writing,
    this.done = const {},
  });

  static const rowHeight = 52.0;

  /// A slot as a card (wide camera tab, A3): number, name, film and a line
  /// of values.
  static const cardHeight = 84.0;
  static const cardGap = AppSpacing.sm;

  /// Text sizes inside a row (name 14, film 12).
  static const _contentFontSizes = [12.0, 14.0];

  /// Rows grow with the system text size so their two lines fit. Android
  /// 14 scales large text less than small, so the height follows the
  /// larger of the factors the row's own text sizes get, not 52 scaled.
  /// The dot track and the rows use the same value so the dots line up.
  static double rowHeightOf(BuildContext context, {bool cards = false}) {
    final scaler = MediaQuery.textScalerOf(context);
    final factor = _contentFontSizes
        .map((size) => scaler.scale(size) / size)
        .reduce(math.max);
    return (cards ? cardHeight : rowHeight) * math.max(1, factor);
  }

  static const _trackWidth = 26.0;

  /// The red dot of a slot (from 1). Tests find it.
  static ValueKey<String> dotKey(int slot) => ValueKey('slot-dot-$slot');

  /// The red ring of a slot waiting to be written. Tests find it.
  static ValueKey<String> ringKey(int slot) => ValueKey('slot-ring-$slot');

  final List<SlotCell> slots;

  /// The picked slot (from 1); null when none is.
  final int? selected;
  final ValueChanged<int>? onSelect;

  /// The rows come in as one wave when first shown (the camera tab, once
  /// the slots are read). The dot track stands still.
  final bool reveal;

  /// Each slot as a card with a gap between, rather than a ruled row.
  final bool cards;

  /// Slots with changes not yet written to the camera.
  final Set<int> pending;

  /// The slot the camera is writing now.
  final int? writing;

  /// Slots just written; a slot entering this set ripples once.
  final Set<int> done;

  Widget _maybeReveal(int index, Widget row) =>
      reveal ? Reveal(index: index, blur: true, child: row) : row;

  @override
  Widget build(BuildContext context) {
    final gap = cards ? cardGap : 0.0;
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
            spacing: gap,
            children: [
              for (var i = 0; i < slots.length; i++)
                _SlotDot(
                  slot: i + 1,
                  cards: cards,
                  filled: slots[i].filled,
                  selected: selected == i + 1,
                  pending: pending.contains(i + 1),
                  writing: writing == i + 1,
                  done: done.contains(i + 1),
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            spacing: gap,
            children: [
              for (var i = 0; i < slots.length; i++)
                _maybeReveal(
                  i,
                  (cards ? _SlotCard.new : _SlotRow.new)(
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
    required this.cards,
    required this.filled,
    required this.selected,
    required this.pending,
    required this.writing,
    required this.done,
  });

  final int slot;
  final bool cards;
  final bool filled;
  final bool selected;
  final bool pending;
  final bool writing;
  final bool done;

  @override
  State<_SlotDot> createState() => _SlotDotState();
}

class _SlotDotState extends State<_SlotDot> with TickerProviderStateMixin {
  /// The ripple from the dot when it is picked or a write ends.
  late final _ripple = AnimationController(
    vsync: this,
    duration: AppMotion.move,
  );

  /// The record lamp while the camera writes this slot: down and back up
  /// in one [AppMotion.lamp].
  late final _lamp = AnimationController(
    vsync: this,
    duration: AppMotion.lamp ~/ 2,
    value: 1,
  );

  bool get _still => AppMotion.of(context, AppMotion.move) == Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(_SlotDot old) {
    super.didUpdateWidget(old);
    final picked = widget.selected && !old.selected;
    final written = widget.done && !old.done;
    if ((picked || written) && !_still) _ripple.forward(from: 0);
    _follow();
  }

  /// Blinks while writing (unless the system asks for less motion), and
  /// stays fully lit otherwise.
  void _follow() {
    if (widget.writing && !_still) {
      if (!_lamp.isAnimating) _lamp.repeat(reverse: true);
    } else if (_lamp.isAnimating || _lamp.value != 1) {
      _lamp.stop();
      _lamp.value = 1;
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    _lamp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lit = widget.selected || widget.writing;
    final ring = widget.pending && !widget.writing;
    return Semantics(
      label: widget.writing
          ? '카메라에 저장 중'
          : ring
          ? '저장하지 않은 변경'
          : null,
      child: SizedBox(
        height: SlotColumn.rowHeightOf(context, cards: widget.cards),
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
            AnimatedOpacity(
              opacity: ring ? 1 : 0,
              duration: AppMotion.of(context, AppMotion.fade),
              child: Container(
                key: ring ? SlotColumn.ringKey(widget.slot) : null,
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.accent, width: 1.5),
                ),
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
                            border: Border.all(
                              color: AppColors.accent,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            FadeTransition(
              opacity: CurvedAnimation(
                parent: _lamp,
                curve: AppMotion.ease,
              ).drive(Tween(begin: AppMotion.lampLow, end: 1)),
              child: AnimatedScale(
                key: SlotColumn.dotKey(widget.slot),
                scale: lit ? 1 : 0,
                duration: AppMotion.of(
                  context,
                  lit ? AppMotion.move : AppMotion.press,
                ),
                curve: lit ? AppMotion.spring : AppMotion.ease,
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
            ),
          ],
        ),
      ),
    );
  }
}

/// A slot as a card: its number at the left and the page's content beside
/// it. The picked card is raised with an accent border, like the phone's
/// slot cards.
class _SlotCard extends StatelessWidget {
  const _SlotCard({
    required this.slot,
    required this.selected,
    required this.first,
    required this.onTap,
    required this.child,
  });

  final int slot;
  final bool selected;

  /// Unused; matches [_SlotRow] so the two can be swapped.
  final bool first;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: FocusRing(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.fade),
              curve: AppMotion.ease,
              height: SlotColumn.rowHeightOf(context, cards: true),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: selected ? AppColors.surfaceRaised : AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: selected ? AppColors.accent : AppColors.line,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.md,
                children: [
                  SizedBox(
                    width: MediaQuery.textScalerOf(context).scale(28),
                    child: Text(
                      'C$slot',
                      style: TextStyle(
                        fontFamily: AppType.dialFamily,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? AppColors.accent
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                  Expanded(child: child),
                ],
              ),
            ),
          ),
        ),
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
