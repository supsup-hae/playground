import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';

/// The camera tab with no camera (board `WaitScreen`, plan B): the tab's own
/// title and seven blank custom setting slot cards, so connecting fills the
/// same cards in place. While it waits (motion J1 + J2, board `FinalWait`)
/// a soft light runs over the blank lines of all cards at once, and one card
/// at a time pops up like a picked card, going round C1–C7. The guidance is a dim
/// note, not boxed blocks; what to check opens only when asked.
class WaitingSlots extends StatefulWidget {
  const WaitingSlots({super.key, this.onBluetooth, this.bluetoothNote});

  /// Opens and closes the "if it does not connect" steps.
  static const helpKey = ValueKey('waiting-slots-help');

  /// Reads the camera's settings backup over Bluetooth (phase 7a).
  static const bluetoothKey = ValueKey('waiting-slots-bluetooth');

  /// Shown only where Bluetooth reading exists (Android). It needs no USB:
  /// with the cable in, the camera answers a Bluetooth backup busy.
  final VoidCallback? onBluetooth;

  /// The second line of the Bluetooth card: the last backup received, or
  /// null for what it can and cannot do.
  final String? bluetoothNote;

  static const bluetoothHint = '설정 백업만 · 슬롯 바꾸기는 USB 로';

  /// How long each card stays picked before the next one pops up.
  static const step = Duration(milliseconds: 450);

  /// One round: the seven cards, then a short rest.
  static const lap = Duration(milliseconds: 450 * 7 + 300);

  /// One pass of the light over the blank lines.
  static const shimmer = Duration(milliseconds: 1600);

  /// How far the picked card lifts.
  static const lift = 6.0;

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
    with TickerProviderStateMixin {
  static const _slots = 7;
  static const _maxWidth = 560.0;
  static const _numberWidth = 34.0;

  /// Skeleton line lengths, so the blank cards do not all look the same.
  static const _nameWidths = [0.62, 0.48, 0.7, 0.4, 0.56, 0.52, 0.44];

  late final _run = AnimationController(
    vsync: this,
    duration: WaitingSlots.lap,
  );
  late final _light = AnimationController(
    vsync: this,
    duration: WaitingSlots.shimmer,
  );
  var _help = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Less motion: the cards stand still; the note still says it waits.
    if (AppMotion.of(context, WaitingSlots.step) == Duration.zero) {
      _run.stop();
      _light.stop();
    } else if (!_run.isAnimating) {
      _run.repeat();
      _light.repeat();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    _light.dispose();
    super.dispose();
  }

  /// 0 at rest, 1 picked: [slot] pops up over 260ms (a little past, the
  /// waiting screen being a rare moment), stays for its step, and settles
  /// back over 180ms while the next card pops up.
  double _picked(int slot) {
    if (!_run.isAnimating) return 0;
    const up = 260.0, down = 180.0;
    final step = WaitingSlots.step.inMilliseconds;
    final t = _run.value * WaitingSlots.lap.inMilliseconds - slot * step;
    if (t < 0 || t > step + down) return 0;
    if (t < up) return AppMotion.spring.transform(t / up);
    if (t < step) return 1;
    return 1 - AppMotion.ease.transform((t - step) / down);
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
          ?_bluetooth(),
          const SizedBox(height: AppSpacing.md),
          const ExcludeSemantics(child: _GhostPlates()),
        ],
      ),
    ),
  );

  static const _dim = TextStyle(fontSize: 12, color: AppColors.textMuted);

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
                  ?_bluetooth(),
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
      style: _quiet(),
      icon: Icon(_help ? AppIcons.caretDown : AppIcons.caretRight, size: 14),
      label: const Text('연결이 안 될 때'),
    ),
  );

  /// The Bluetooth entry above the slot cards (decided T1 A, 2026-12-16):
  /// what it does and, once a backup came in, when and how big the last
  /// one was. Only here, with no USB camera: with the cable in, the camera
  /// answers a Bluetooth backup busy.
  Widget? _bluetooth() => switch (widget.onBluetooth) {
    null => null,
    final onPressed => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xs, bottom: AppSpacing.sm),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.fromLTRB(
          14,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: AppColors.line),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            const Icon(
              AppIcons.bluetooth,
              size: 22,
              color: AppColors.textMuted,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  const Text(
                    '블루투스로 백업 받기',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  RollSwitcher(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      widget.bluetoothNote ?? WaitingSlots.bluetoothHint,
                      key: ValueKey(widget.bluetoothNote),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _dim,
                    ),
                  ),
                ],
              ),
            ),
            OutlinedButton(
              key: WaitingSlots.bluetoothKey,
              onPressed: onPressed,
              style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
              child: const Text('받기'),
            ),
          ],
        ),
      ),
    ),
  };

  ButtonStyle _quiet() => TextButton.styleFrom(
    foregroundColor: AppColors.textMuted,
    padding: EdgeInsets.zero,
    // Keeps the theme's font; only the size changes.
    textStyle: DefaultTextStyle.of(context).style.copyWith(fontSize: 12),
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
    final body = Row(
      spacing: AppSpacing.md,
      children: [
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(_numberWidth),
          child: AnimatedBuilder(
            animation: _run,
            builder: (context, _) => Text(
              'C${slot + 1}',
              style: TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Color.lerp(
                  AppColors.textDim,
                  AppColors.accent,
                  _picked(slot).clamp(0.0, 1.0),
                ),
              ),
            ),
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
    );
    return AnimatedBuilder(
      animation: _run,
      child: body,
      builder: (context, body) {
        final picked = _picked(slot);
        final on = picked.clamp(0.0, 1.0);
        return Transform.translate(
          offset: Offset(0, -WaitingSlots.lift * picked),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: Color.lerp(
                AppColors.background,
                AppColors.surfaceRaised,
                on,
              ),
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: Color.lerp(AppColors.divider, AppColors.accent, on)!,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45 * on),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: body,
          ),
        );
      },
    );
  }

  /// A blank line. A soft light runs over all of them at once (J1).
  Widget _bar(double width) => AnimatedBuilder(
    animation: _light,
    builder: (context, _) {
      final x = _light.isAnimating ? -0.3 + 1.6 * _light.value : -1.0;
      return Container(
        width: width,
        height: 8,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          gradient: LinearGradient(
            colors: const [
              AppColors.surface,
              AppColors.surfaceRaised,
              AppColors.surface,
            ],
            stops: [
              (x - 0.15).clamp(0.0, 1.0),
              x.clamp(0.0, 1.0),
              (x + 0.15).clamp(0.0, 1.0),
            ],
          ),
        ),
      );
    },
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
