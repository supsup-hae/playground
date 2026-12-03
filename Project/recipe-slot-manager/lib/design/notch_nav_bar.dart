import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// 하단 막대의 칸 하나. [label] 은 칸에 보이는 짧은 이름, [tooltip] 은 화면 읽기와
/// 마우스를 올렸을 때 보이는 전체 이름(없으면 [label]).
class NotchNavItem {
  const NotchNavItem({
    required this.icon,
    required this.label,
    this.selectedIcon,
    this.tooltip,
    this.notice,
  });

  final IconData icon;

  /// Shown instead of [icon] while this cell is picked (a filled shape).
  final IconData? selectedIcon;
  final String label;
  final String? tooltip;

  /// Something waiting there (an amber dot on the icon), said this way.
  final String? notice;

  String get fullLabel => tooltip ?? label;

  /// What a screen reader says: the full name, led by the visible [label]
  /// so a name heard matches the name seen.
  String get spokenLabel => [
    tooltip == null || tooltip!.contains(label) ? fullLabel : '$label $tooltip',
    ?notice,
  ].join(', ');
}

/// 화면 아래에 파인 홈(앱 마크의 슬롯)에 칸을 둔 하단 막대. 고른 칸에는 화면 바탕이 흘러내려
/// 온 노치가 놓이고 양쪽 위 모서리는 오목하게 바탕과 이어진다. 고른 칸 이름 아래에 빨간 점이 켜진다.
///
/// 맥·안드로이드 같은 짜임이다. [dock] 이면(넓은 창) 칸 묶음이 가운데 [dockWidth] 까지만 넓어지고,
/// 아니면(휴대폰) 폭을 똑같이 나눈다. 아래 여백(제스처 막대)까지 홈 색으로 채운다.
class NotchNavBar extends StatelessWidget {
  static const noticeKey = ValueKey('nav-notice');

  const NotchNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelected,
    this.dock = false,
    this.shortcutLabel,
  });

  static const compactHeight = 68.0;
  static const dockHeight = 66.0;
  static const dockWidth = 560.0;

  /// [index] 번 칸. 시험에서 찾는다.
  static ValueKey<String> cellKey(int index) => ValueKey('notch-nav-$index');

  final List<NotchNavItem> items;
  final int selected;
  final ValueChanged<int> onSelected;
  final bool dock;

  /// 칸 번호(0부터)의 단축키 표시(⌘1 등). 마우스를 올렸을 때 이름 뒤에 붙인다.
  final String Function(int index)? shortcutLabel;

  @override
  Widget build(BuildContext context) {
    final height = dock ? dockHeight : compactHeight;
    final gap = dock ? 6.0 : 4.0;
    final fillet = dock ? 12.0 : 10.0;
    final insets = MediaQuery.paddingOf(context);
    final bottomInset = insets.bottom;
    return Container(
      height: height + bottomInset,
      color: AppColors.recess,
      child: Stack(
        children: [
          // 위 가장자리를 바탕보다 한 단 깊게 보이는 안쪽 그림자.
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xE6000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
          // 가로로 눕힌 휴대폰의 노치·제스처 영역은 피하고, 홈 색은 끝까지 채운다.
          Padding(
            padding: EdgeInsets.only(left: insets.left, right: insets.right),
            child: Align(
              alignment: Alignment.topCenter,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final width = dock
                      ? constraints.maxWidth.clamp(0.0, dockWidth)
                      : constraints.maxWidth;
                  final cell = width / items.length;
                  return SizedBox(
                    width: width,
                    height: height,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(end: selected.toDouble()),
                      // Pressed tens of times a day: no overshoot, no
                      // longer than a move (2026-12-01 audit).
                      duration: AppMotion.of(context, AppMotion.move),
                      curve: AppMotion.ease,
                      builder: (context, position, child) => CustomPaint(
                        painter: _NotchPainter(
                          left: position * cell,
                          width: cell,
                          gap: gap,
                          fillet: fillet,
                          height: height - 8,
                        ),
                        child: child,
                      ),
                      child: Row(
                        children: [
                          for (var i = 0; i < items.length; i++)
                            SizedBox(
                              width: cell,
                              height: height,
                              child: _Cell(
                                key: cellKey(i),
                                item: items[i],
                                selected: i == selected,
                                compact: !dock,
                                tooltip: shortcutLabel == null
                                    ? null
                                    : '${items[i].fullLabel}  ${shortcutLabel!(i)}',
                                onTap: () => onSelected(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.item,
    required this.selected,
    required this.compact,
    required this.onTap,
    this.tooltip,
  });

  final NotchNavItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.text : AppColors.textDim;
    final fade = AppMotion.of(context, AppMotion.fade);
    final content = Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      // 글자를 크게 키우면 칸 안에서 줄여 넘치지 않게 한다.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: color),
              duration: fade,
              builder: (context, c, _) => Stack(
                clipBehavior: Clip.none,
                children: [
                  MotionIcon(
                    selected ? item.selectedIcon ?? item.icon : item.icon,
                    size: compact ? 22 : 20,
                    color: c,
                    motion: IconMotion.hop,
                    active: selected,
                  ),
                  if (item.notice != null)
                    const Positioned(
                      top: -2,
                      right: -4,
                      child: SizedBox.square(
                        key: NotchNavBar.noticeKey,
                        dimension: 6,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.danger,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            AnimatedDefaultTextStyle(
              duration: fade,
              // On the theme's text, so the font family carries over.
              style: DefaultTextStyle.of(context).style.merge(
                TextStyle(
                  fontSize: 12,
                  height: 16 / 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? AppColors.onChip : AppColors.textDim,
                ),
              ),
              child: Text(item.label, maxLines: 1, softWrap: false),
            ),
            const SizedBox(height: AppSpacing.xs),
            _Dot(on: selected),
          ],
        ),
      ),
    );
    final ink = FocusRing(
      radius: AppRadius.lg,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        splashColor: Colors.transparent,
        highlightColor: AppColors.text.withValues(alpha: 0.06),
        hoverColor: AppColors.text.withValues(alpha: 0.04),
        child: ExcludeSemantics(child: content),
      ),
    );
    // 칸 하나가 화면 읽기 노드 하나: 전체 이름, 단추, 고른 상태.
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        label: item.spokenLabel,
        child: tooltip == null
            ? ink
            : Tooltip(message: tooltip, excludeFromSemantics: true, child: ink),
      ),
    );
  }
}

/// 고른 칸 아래 끝의 빨간 점. 고르면 튀어나오며 켜진다.
class _Dot extends StatelessWidget {
  const _Dot({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: AppMotion.of(context, const Duration(milliseconds: 480)),
      curve: AppMotion.spring,
      builder: (context, t, _) => Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.lerp(AppColors.line, AppColors.accent, t.clamp(0, 1)),
          boxShadow: [
            if (t > 0)
              BoxShadow(
                color: AppColors.accent.withValues(alpha: 0.75 * t.clamp(0, 1)),
                blurRadius: 8,
                spreadRadius: 2 * t.clamp(0, 1),
              ),
          ],
        ),
      ),
    );
  }
}

/// 고른 칸의 노치: 아래 모서리는 둥근 탭, 양쪽 위는 오목한 모서리로 바탕과 이어진다.
class _NotchPainter extends CustomPainter {
  const _NotchPainter({
    required this.left,
    required this.width,
    required this.gap,
    required this.fillet,
    required this.height,
  });

  final double left;
  final double width;
  final double gap;
  final double fillet;
  final double height;

  static const _bottomRadius = AppRadius.xl;

  @override
  void paint(Canvas canvas, Size size) {
    final l = left + gap;
    final r = left + width - gap;
    final f = fillet;
    final path = Path()
      ..addRRect(
        RRect.fromLTRBAndCorners(
          l,
          0,
          r,
          height,
          bottomLeft: const Radius.circular(_bottomRadius),
          bottomRight: const Radius.circular(_bottomRadius),
        ),
      )
      // 왼쪽 위 오목 모서리: 정사각형에서 사분원을 뺀 모양.
      ..moveTo(l - f, 0)
      ..lineTo(l, 0)
      ..lineTo(l, f)
      ..arcToPoint(
        Offset(l - f, 0),
        radius: Radius.circular(f),
        clockwise: false,
      )
      ..close()
      // 오른쪽 위 오목 모서리.
      ..moveTo(r + f, 0)
      ..lineTo(r, 0)
      ..lineTo(r, f)
      ..arcToPoint(Offset(r + f, 0), radius: Radius.circular(f))
      ..close();
    canvas.drawPath(path, Paint()..color = AppColors.background);
  }

  @override
  bool shouldRepaint(_NotchPainter old) =>
      old.left != left ||
      old.width != width ||
      old.gap != gap ||
      old.fillet != fillet ||
      old.height != height;
}
