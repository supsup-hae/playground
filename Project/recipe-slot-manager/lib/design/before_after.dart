import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// Two pictures of the same size under one white line: [before] shows left
/// of the line, [after] right of it. Drag or tap to move the line.
class BeforeAfter extends StatefulWidget {
  const BeforeAfter({
    super.key,
    required this.before,
    required this.after,
    this.beforeLabel = '전',
    this.afterLabel = '후',
  });

  final Widget before;
  final Widget after;
  final String beforeLabel;
  final String afterLabel;

  static const lineKey = ValueKey('before-after-line');

  @override
  State<BeforeAfter> createState() => _BeforeAfterState();
}

class _BeforeAfterState extends State<BeforeAfter> {
  /// Where the line is, 0 (all after) to 1 (all before).
  var _at = 0.5;

  void _move(double at) => setState(() => _at = at.clamp(0, 1));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Semantics(
          slider: true,
          label: '${widget.beforeLabel}과 ${widget.afterLabel} 비교',
          value: '${(_at * 100).round()}%',
          increasedValue: '${((_at + 0.1).clamp(0, 1) * 100).round()}%',
          decreasedValue: '${((_at - 0.1).clamp(0, 1) * 100).round()}%',
          onIncrease: () => _move(_at + 0.1),
          onDecrease: () => _move(_at - 0.1),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) => _move(d.localPosition.dx / width),
            onTapDown: (d) => _move(d.localPosition.dx / width),
            child: Stack(
              children: [
                widget.after,
                Positioned.fill(
                  child: ClipRect(
                    clipper: _LeftClipper(_at),
                    child: widget.before,
                  ),
                ),
                _tag(widget.beforeLabel, left: AppSpacing.sm, show: _at > 0.15),
                _tag(widget.afterLabel, right: AppSpacing.sm, show: _at < 0.85),
                Positioned(
                  key: BeforeAfter.lineKey,
                  left: width * _at - 14,
                  top: 0,
                  bottom: 0,
                  width: 28,
                  child: const _Line(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tag(String text, {double? left, double? right, required bool show}) {
    return Positioned(
      left: left,
      right: right,
      bottom: AppSpacing.sm,
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: AppMotion.of(context, AppMotion.fade),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0x99000000),
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 2,
            ),
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, color: Color(0xFFFFFFFF)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) {
    const white = Color(0xFFFFFFFF);
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(width: 2, color: white),
        Container(
          width: 24,
          height: 24,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: white,
            boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 6)],
          ),
        ),
      ],
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.at);

  final double at;

  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * at, size.height);

  @override
  bool shouldReclip(_LeftClipper old) => old.at != at;
}
