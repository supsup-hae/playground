import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';

/// The camera tab with no camera (board `WaitScreen`, plan B): the tab's own
/// title and seven blank custom setting slot cards whose numbers light in
/// turn, so connecting fills the same cards in place. The guidance is a dim
/// note, not boxed blocks; what to check opens only when asked.
class WaitingSlots extends StatefulWidget {
  const WaitingSlots({super.key});

  /// Opens and closes the "if it does not connect" steps.
  static const helpKey = ValueKey('waiting-slots-help');

  /// How long each slot number stays lit.
  static const step = Duration(milliseconds: 350);

  static const steps = [
    (AppIcons.plugs, 'USB 케이블 연결', '휴대폰은 USB-C, Mac은 USB 포트에 연결합니다'),
    (AppIcons.power, '카메라 전원 켜기', '케이블을 연결한 뒤에 켜도 됩니다'),
    (
      AppIcons.camera,
      'PC 연결 모드',
      '카메라 메뉴 › 연결 설정 › PC 연결 모드 › USB RAW 변환/백업 복원',
    ),
  ];

  @override
  State<WaitingSlots> createState() => _WaitingSlotsState();
}

class _WaitingSlotsState extends State<WaitingSlots>
    with SingleTickerProviderStateMixin {
  static const _slots = 7;
  static const _maxWidth = 560.0;
  static const _numberWidth = 34.0;

  /// Skeleton line lengths, so the blank cards do not all look the same.
  static const _nameWidths = [0.62, 0.48, 0.7, 0.4, 0.56, 0.52, 0.44];

  late final _run = AnimationController(
    vsync: this,
    // One step all dark, then C1–C7 light one by one and stay lit.
    duration: WaitingSlots.step * (_slots + 1),
  );
  var _help = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Less motion: the numbers stay dim; the note still says it waits.
    if (AppMotion.of(context, WaitingSlots.step) == Duration.zero) {
      _run.stop();
    } else if (!_run.isAnimating) {
      _run.repeat();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        constraints.maxWidth >= AppBreakpoints.split ? _wide() : _narrow(),
  );

  /// The camera tab's own frame (slots on the left, the picked slot on the
  /// right) with nothing in it yet, so connecting fills it in place
  /// (WideOptions 1-B).
  Widget _wide() => TitledScreen(
    title: '카메라',
    subtitle: '연결 안 됨',
    child: FramedSplit(
      side: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          for (var slot = 0; slot < _slots; slot++) ...[
            _blankCard(slot),
            const SizedBox(height: AppSpacing.sm),
          ],
        ],
      ),
      main: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _note(),
          _helpToggle(),
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.fade),
            curve: AppMotion.ease,
            alignment: Alignment.topLeft,
            child: _help ? _steps() : const SizedBox(width: double.infinity),
          ),
          const SizedBox(height: AppSpacing.md),
          const ExcludeSemantics(child: _GhostPlates()),
        ],
      ),
    ),
  );

  static const _dim = TextStyle(fontSize: 13, color: AppColors.textMuted);

  Widget _note() => const Row(
    spacing: AppSpacing.sm,
    children: [
      Icon(AppIcons.plugs, size: 16, color: AppColors.textMuted),
      Expanded(child: Text('카메라를 USB로 연결하면 사용자 설정을 바로 불러옵니다', style: _dim)),
    ],
  );

  Widget _narrow() {
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        // The head stands above the list, like the other tabs, so it stays
        // still while the tab turns.
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const TabHead(
              title: Text('카메라', style: AppType.screenTitle),
              subtitle: '연결 안 됨',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  0,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                children: [
                  _note(),
                  _helpToggle(),
                  AnimatedSize(
                    duration: AppMotion.of(context, AppMotion.fade),
                    curve: AppMotion.ease,
                    alignment: Alignment.topLeft,
                    child: _help
                        ? _steps()
                        : const SizedBox(width: double.infinity),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (var slot = 0; slot < _slots; slot++) ...[
                    _blankCard(slot),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _helpToggle() => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      key: WaitingSlots.helpKey,
      onPressed: () => setState(() => _help = !_help),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textMuted,
        padding: EdgeInsets.zero,
        // Keeps the theme's font; only the size changes.
        textStyle: DefaultTextStyle.of(context).style.copyWith(fontSize: 13),
      ),
      icon: Icon(_help ? AppIcons.caretDown : AppIcons.caretRight, size: 14),
      label: const Text('연결이 안 될 때'),
    ),
  );

  /// The checks as dim lines under the toggle: no frame, no fill.
  Widget _steps() => Padding(
    padding: const EdgeInsets.only(left: AppSpacing.xs, bottom: AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        for (final (i, (icon, title, body)) in WaitingSlots.steps.indexed)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              Text(
                '${i + 1}',
                style: const TextStyle(
                  fontFamily: AppType.dialFamily,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDim,
                ),
              ),
              Icon(icon, size: 16, color: AppColors.textMuted),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$title\n',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                      TextSpan(text: body),
                    ],
                  ),
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: AppColors.textDim,
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _blankCard(int slot) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(_numberWidth),
            child: AnimatedBuilder(
              animation: _run,
              builder: (context, _) {
                final lit =
                    _run.isAnimating &&
                    slot < (_run.value * (_slots + 1)).floor();
                return Text(
                  'C${slot + 1}',
                  style: TextStyle(
                    fontFamily: AppType.dialFamily,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: lit ? AppColors.accent : AppColors.textDim,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.xs,
                children: [
                  _bar(constraints.maxWidth * _nameWidths[slot]),
                  _bar(constraints.maxWidth * 0.28),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(double width) => Container(
    width: width,
    height: 8,
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
  );
}

/// Faint outlines of the FILM, TONE and WHITE BALANCE plates, where the
/// picked slot's values will be once the camera is read.
class _GhostPlates extends StatelessWidget {
  const _GhostPlates();

  static Widget _plate(String title, int rows) => PlateCard(
    title: title,
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.md,
        children: [
          for (var i = 0; i < rows; i++)
            FractionallySizedBox(
              widthFactor: 0.4 + 0.1 * (i % 4),
              child: Container(
                height: 8,
                decoration: BoxDecoration(
                  color: AppColors.surfaceRaised,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: 0.4,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        _plate('FILM', 3),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              Expanded(child: _plate('TONE', 4)),
              Expanded(child: _plate('WHITE BALANCE', 4)),
            ],
          ),
        ),
      ],
    ),
  );
}
