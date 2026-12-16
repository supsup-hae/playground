import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/ble/ble_backup.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/formats.dart';

/// Reads the camera's settings backup over Bluetooth (phase 7a, Android) in
/// a sheet from the bottom (decided T2 A, T3, T4, 2026-12-16; board
/// `BtMotion`): five step lines, the pairing help under its line, then the
/// file kept or, for each failure, a short line, help and the one button
/// that can fix it. Read only: nothing is written to the camera.
///
/// [camera] carries the camera's name while the Bluetooth link is open, for
/// the camera bar; it is cleared when the sheet closes.
Future<void> showBleBackupSheet(
  BuildContext context,
  BleBackupReader reader, {
  ValueNotifier<String?>? camera,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  // A stray tap on the screen should not stop a pairing; the back key and
  // [그만두기] do.
  isDismissible: false,
  enableDrag: false,
  backgroundColor: AppColors.surface,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
    side: BorderSide(color: AppColors.line),
  ),
  sheetAnimationStyle: AnimationStyle(
    duration: AppMotion.change(context, AppMotion.open),
    reverseDuration: AppMotion.close,
    curve: AppMotion.ease,
  ),
  builder: (_) => BleBackupSheet(reader: reader, camera: camera),
).whenComplete(() => camera?.value = null);

/// The five lines; [BleStep.waiting] and [BleStep.receiving] share the last.
enum BleLine { find, connect, pair, register, receive }

enum _Mark { todo, now, done, skip, fail }

/// What a failure says and the one thing that can be done about it.
class BleFailure {
  const BleFailure(this.title, {this.help, this.action});

  final String title;
  final String? help;
  final BleFix? action;

  static BleFailure of(BleBackupError e) => switch (e.code) {
    'denied' => const BleFailure(
      '블루투스 권한이 필요합니다',
      help: '근처의 카메라를 찾고 연결하려면 권한을 허용해야 합니다.',
      action: BleFix.allow,
    ),
    'disabled' => const BleFailure('휴대폰 블루투스가 꺼져 있습니다', action: BleFix.turnOn),
    'notFound' => const BleFailure(
      '카메라를 찾지 못했습니다',
      help: '카메라 블루투스를 켜고, 처음이면 카메라에서 페어링을 시작하세요.',
      action: BleFix.search,
    ),
    'notPaired' => const BleFailure(
      '페어링하지 못했습니다',
      help: '카메라에서 페어링을 시작하고, 두 기기에 같은 6자리 숫자가 뜨면 모두 확인을 누르세요.',
      action: BleFix.pair,
    ),
    'busy' => const BleFailure(
      '카메라가 바쁩니다',
      help: 'USB 케이블을 빼고 카메라 메뉴를 닫은 뒤 다시 하세요.',
      action: BleFix.again,
    ),
    'noAnswer' => const BleFailure(
      '카메라가 답하지 않습니다',
      help: '카메라를 켜고 휴대폰 가까이 둔 뒤 다시 하세요.',
      action: BleFix.again,
    ),
    'protocol' => const BleFailure(
      '이 카메라에서 받지 못했습니다',
      help: '자세한 내용은 작업 기록에 남았습니다.',
    ),
    _ => BleFailure(e.message),
  };
}

enum BleFix {
  allow('권한 허용'),
  settings('설정 열기'),
  turnOn('블루투스 켜기'),
  search('다시 찾기'),
  pair('다시 페어링'),
  again('다시');

  const BleFix(this.label);

  final String label;
}

class BleBackupSheet extends StatefulWidget {
  const BleBackupSheet({super.key, required this.reader, this.camera});

  static const cancelKey = ValueKey('ble-backup-cancel');
  static const closeKey = ValueKey('ble-backup-close');
  static const fixKey = ValueKey('ble-backup-fix');

  static const lines = ['카메라 찾기', '연결', '페어링', '카메라에 등록', '받기'];

  static const pairHelp = '카메라와 휴대폰에 같은 6자리 숫자가 뜹니다. 같으면 두 곳 모두 확인을 누르세요.';

  final BleBackupReader reader;
  final ValueNotifier<String?>? camera;

  static BleLine lineOf(BleStep step) => switch (step) {
    BleStep.searching => BleLine.find,
    BleStep.connecting => BleLine.connect,
    BleStep.pairing => BleLine.pair,
    BleStep.registering => BleLine.register,
    BleStep.waiting || BleStep.receiving => BleLine.receive,
  };

  /// The camera's advertised name without the serial tail (`X-T5_1234`).
  static String cameraName(String label) =>
      label.replaceFirst(RegExp(r'_[0-9A-Za-z]{1,8}$'), '');

  @override
  State<BleBackupSheet> createState() => _BleBackupSheetState();
}

class _BleBackupSheetState extends State<BleBackupSheet> {
  /// The furthest line reached; a reconnect after pairing does not step back.
  BleLine? _at;
  var _paired = false;
  String? _camera;
  int? _received;
  BleBackupResult? _result;
  BleBackupError? _error;
  BleLine? _failedAt;
  late DateTime _started;

  /// Bumped on each run, so the lines come in again as one wave.
  var _run = 0;

  /// Refusals so far: after the second, Android no longer asks, so the
  /// button opens the app's settings instead.
  var _denials = 0;

  bool get _running => _result == null && _error == null;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void dispose() {
    // Closed by the back key while reading: stop it.
    if (_running) widget.reader.cancel();
    super.dispose();
  }

  /// Once the sheet has gone, whoever opened it clears the name.
  void _setCamera(String? name) {
    final camera = widget.camera;
    if (camera != null && mounted) camera.value = name;
  }

  Future<void> _read() async {
    setState(() {
      _at = null;
      _paired = false;
      _received = null;
      _result = null;
      _error = null;
      _failedAt = null;
      _run++;
    });
    _started = DateTime.now();
    try {
      final result = await widget.reader.read(
        onFound: (label) {
          final name = BleBackupSheet.cameraName(label);
          _setCamera(name);
          if (mounted) setState(() => _camera = name);
        },
        onStep: (step, {received}) {
          if (!mounted) return;
          setState(() {
            final line = BleBackupSheet.lineOf(step);
            if (line == BleLine.pair) _paired = true;
            if (_at == null || line.index > _at!.index) _at = line;
            _received = received;
          });
        },
      );
      _setCamera(null);
      if (mounted) setState(() => _result = result);
    } on BleBackupError catch (e) {
      _setCamera(null);
      if (e.code == 'cancelled') return;
      widget.reader.log.add('블루투스 백업 실패 (${e.code}): ${e.message}');
      if (!mounted) return;
      setState(() {
        if (e.code == 'denied') _denials++;
        _error = e;
        _failedAt = switch (e.code) {
          // Before anything was looked for: the first line.
          'denied' || 'disabled' || 'unsupported' => BleLine.find,
          'notPaired' => BleLine.pair,
          _ => _at ?? BleLine.find,
        };
      });
    }
  }

  Future<void> _fix(BleFix fix) async {
    switch (fix) {
      case BleFix.settings:
        await widget.reader.link.openSettings();
        return;
      case BleFix.turnOn:
        if (!await widget.reader.link.requestEnable()) return;
      case BleFix.allow || BleFix.search || BleFix.pair || BleFix.again:
        break;
    }
    if (mounted) await _read();
  }

  _Mark _mark(BleLine line) {
    if (_result != null) return _Mark.done;
    if (_failedAt == line) return _Mark.fail;
    final at = _failedAt ?? _at;
    if (at == null || line.index > at.index) return _Mark.todo;
    if (line == at) return _error == null ? _Mark.now : _Mark.todo;
    if (line == BleLine.pair && !_paired) return _Mark.skip;
    return _Mark.done;
  }

  String _right(BleLine line, _Mark mark) => switch ((line, mark)) {
    (BleLine.pair, _Mark.todo) when _error == null => '처음 한 번만',
    (BleLine.pair, _Mark.skip) => '페어링됨',
    (BleLine.receive, _Mark.now) => switch (_received) {
      final bytes? => formatBytes(bytes),
      null => '준비 중',
    },
    _ => '',
  };

  @override
  Widget build(BuildContext context) {
    final failure = switch (_error) {
      final e? => BleFailure.of(e),
      null => null,
    };
    final fix = switch (failure?.action) {
      BleFix.allow when _denials >= 2 => BleFix.settings,
      final action => action,
    };
    final lines = Column(
      key: ValueKey('lines-$_run'),
      children: [
        for (final line in BleLine.values)
          Reveal(
            index: line.index,
            child: _StepLine(
              label: BleBackupSheet.lines[line.index],
              mark: _mark(line),
              right: _right(line, _mark(line)),
              last: line == BleLine.receive,
              receiving: line == BleLine.receive && _received != null,
              help: switch (line) {
                _ when _failedAt == line && failure != null => _helpText(
                  failure,
                ),
                BleLine.pair when _running && _at == BleLine.pair => const Text(
                  BleBackupSheet.pairHelp,
                ),
                _ => null,
              },
            ),
          ),
      ],
    );
    final body = switch (_result) {
      final result? => _Done(
        key: const ValueKey('done'),
        result: result,
        seconds: DateTime.now().difference(_started).inSeconds,
      ),
      null => lines,
    };
    final actions = switch ((_running, _result)) {
      (true, _) => ActionRow(
        key: const ValueKey('running'),
        children: [
          OutlinedButton(
            key: BleBackupSheet.cancelKey,
            onPressed: () => Navigator.pop(context),
            child: const Text('그만두기'),
          ),
        ],
      ),
      (_, _?) => ActionRow(
        key: const ValueKey('done'),
        children: [
          FilledButton(
            key: BleBackupSheet.closeKey,
            onPressed: () => Navigator.pop(context),
            child: const Text('닫기'),
          ),
        ],
      ),
      _ => ActionRow(
        key: ValueKey('failed-${fix?.name}'),
        children: [
          if (fix == null)
            FilledButton(
              key: BleBackupSheet.closeKey,
              onPressed: () => Navigator.pop(context),
              child: const Text('닫기'),
            )
          else ...[
            TextButton(
              key: BleBackupSheet.closeKey,
              onPressed: () => Navigator.pop(context),
              child: const Text('닫기'),
            ),
            FilledButton(
              key: BleBackupSheet.fixKey,
              onPressed: () => _fix(fix),
              child: Text(fix.label),
            ),
          ],
        ],
      ),
    };
    final fade = AppMotion.of(context, AppMotion.fade);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                decoration: BoxDecoration(
                  color: AppColors.lineStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              '블루투스로 백업 받기',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: AppSpacing.xs),
            RollSwitcher(
              alignment: Alignment.centerLeft,
              child: Text(
                [?_camera, '설정 백업'].join(' · '),
                key: ValueKey(_camera),
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            AnimatedSize(
              duration: AppMotion.of(context, AppMotion.move),
              curve: AppMotion.ease,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: fade,
                switchInCurve: AppMotion.ease,
                child: body,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            AnimatedSwitcher(duration: fade, child: actions),
          ],
        ),
      ),
    );
  }

  Widget _helpText(BleFailure failure) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: failure.title,
          style: const TextStyle(
            color: AppColors.text,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (failure.help case final help?) TextSpan(text: '. $help'),
      ],
    ),
  );
}

/// One step: its mark, its name, a value on the right, the line down to the
/// next step and, under it, help that opens with its height.
class _StepLine extends StatelessWidget {
  const _StepLine({
    required this.label,
    required this.mark,
    required this.right,
    required this.last,
    required this.receiving,
    this.help,
  });

  static const height = 48.0;
  static const markSize = 24.0;

  /// Room between a mark and the line to the next one.
  static const railGap = 14.0;

  final String label;
  final _Mark mark;
  final String right;
  final bool last;
  final bool receiving;
  final Widget? help;

  @override
  Widget build(BuildContext context) {
    final strong = mark == _Mark.now || mark == _Mark.fail;
    final color = switch (mark) {
      _Mark.todo => AppColors.faint,
      _Mark.now || _Mark.fail => AppColors.text,
      _Mark.done || _Mark.skip => AppColors.textMuted,
    };
    final fade = AppMotion.of(context, AppMotion.fade);
    final help = this.help;
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: AlignmentDirectional.centerStart,
              children: [
                // From under this mark to just above the next one; hidden
                // while help opens below.
                if (!last)
                  Positioned(
                    left: _StepLine.markSize / 2 - 1,
                    top: height / 2 + railGap,
                    width: 2,
                    height: height - 2 * railGap,
                    child: AnimatedOpacity(
                      opacity: help == null ? 1 : 0,
                      duration: fade,
                      child: _Rail(mark: mark),
                    ),
                  ),
                Row(
                  spacing: AppSpacing.md,
                  children: [
                    SizedBox.square(
                      dimension: _StepLine.markSize,
                      child: _MarkIcon(mark: mark),
                    ),
                    Expanded(
                      child: AnimatedDefaultTextStyle(
                        duration: fade,
                        curve: AppMotion.ease,
                        // Keeps the theme's font; only these change.
                        style: DefaultTextStyle.of(context).style.copyWith(
                          fontSize: 16,
                          color: color,
                          fontWeight: strong
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                        child: Text(label),
                      ),
                    ),
                    RollSwitcher(
                      hug: true,
                      child: Text(
                        right,
                        key: ValueKey(right),
                        style: receiving
                            ? const TextStyle(
                                fontFamily: AppType.dialFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.text,
                              )
                            : const TextStyle(
                                fontSize: 14,
                                color: AppColors.textMuted,
                              ),
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: _StepLine.markSize + AppSpacing.md,
                  right: 0,
                  bottom: 5,
                  height: 2,
                  child: AnimatedOpacity(
                    opacity: receiving && mark == _Mark.now ? 1 : 0,
                    duration: fade,
                    curve: AppMotion.ease,
                    child: const _Feed(),
                  ),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.move),
            curve: AppMotion.ease,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: fade,
              child: help == null
                  ? const SizedBox(width: double.infinity)
                  : Container(
                      key: ValueKey(help.hashCode),
                      width: double.infinity,
                      margin: const EdgeInsets.only(
                        left: _StepLine.markSize + AppSpacing.md,
                        bottom: AppSpacing.md,
                      ),
                      padding: const EdgeInsets.all(AppSpacing.md),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceRaised,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: DefaultTextStyle.merge(
                        style: const TextStyle(
                          fontSize: 14,
                          height: 20 / 14,
                          color: AppColors.textMuted,
                        ),
                        child: help,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The line down to the next step, filling green from the top once the step
/// is done (decided A, 2026-12-16), grey when pairing was not needed.
class _Rail extends StatelessWidget {
  const _Rail({required this.mark});

  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    final filled = mark == _Mark.done || mark == _Mark.skip;
    // The check draws first, then the line fills.
    const delay = 120, fill = 300;
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.line,
            borderRadius: BorderRadius.all(Radius.circular(1)),
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween(end: filled ? 1 : 0),
          duration: AppMotion.of(
            context,
            const Duration(milliseconds: delay + fill),
          ),
          curve: const Interval(
            delay / (delay + fill),
            1,
            curve: AppMotion.ease,
          ),
          builder: (_, t, _) => Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.diagonal3Values(1, t, 1),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: mark == _Mark.skip
                    ? AppColors.textDim
                    : AppColors.success,
                borderRadius: const BorderRadius.all(Radius.circular(1)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A step's mark: a ring to come, the red dot breathing while it runs, a
/// check that draws itself, a dash for a step not needed, a warning.
class _MarkIcon extends StatelessWidget {
  const _MarkIcon({required this.mark});

  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    final fade = AppMotion.of(context, AppMotion.fade);
    final child = switch (mark) {
      _Mark.todo => Container(
        key: const ValueKey('todo'),
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.lineStrong, width: 2),
        ),
      ),
      _Mark.now => const _Breath(key: ValueKey('now')),
      _Mark.done => const _DrawnCheck(
        key: ValueKey('done'),
        size: 20,
        color: AppColors.success,
      ),
      _Mark.skip => Container(
        key: const ValueKey('skip'),
        width: 10,
        height: 2,
        color: AppColors.textDim,
      ),
      _Mark.fail => const Arrive(
        key: ValueKey('fail'),
        child: Icon(AppIcons.warningCircle, size: 20, color: AppColors.accent),
      ),
    };
    return Center(
      child: AnimatedSwitcher(
        duration: fade,
        switchInCurve: AppMotion.ease,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween(begin: 0.5, end: 1.0).animate(animation),
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// The working dot: grows to 1.35 and dims a little once every 1.6 s, like
/// the dots of [BrandSpinner]. Still with reduce motion.
class _Breath extends StatefulWidget {
  const _Breath({super.key});

  @override
  State<_Breath> createState() => _BreathState();
}

class _BreathState extends State<_Breath> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  static const _peakAt = 0.45;

  static double _swell(double t) => t < _peakAt
      ? AppMotion.ease.transform(t / _peakAt)
      : 1 - AppMotion.ease.transform((t - _peakAt) / (1 - _peakAt));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (_, child) {
      final s = _swell(_controller.value);
      return Opacity(
        opacity: 1 - 0.2 * s,
        child: Transform.scale(scale: 1 + 0.35 * s, child: child),
      );
    },
    child: Container(
      width: 8,
      height: 8,
      decoration: const BoxDecoration(
        color: AppColors.accent,
        shape: BoxShape.circle,
      ),
    ),
  );
}

/// A check mark drawn along its stroke over [AppMotion.move].
class _DrawnCheck extends StatelessWidget {
  const _DrawnCheck({
    super.key,
    required this.size,
    required this.color,
    this.delay = const Duration(milliseconds: 80),
  });

  final double size;
  final Color color;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    final total = delay + AppMotion.move;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.of(context, total),
      curve: Interval(
        delay.inMilliseconds / total.inMilliseconds,
        1,
        curve: AppMotion.ease,
      ),
      builder: (_, t, _) => CustomPaint(
        size: Size.square(size),
        painter: _CheckPainter(t, color),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final path = Path()
      ..moveTo(5 * s, 12.5 * s)
      ..lineTo(10 * s, 17.5 * s)
      ..lineTo(19 * s, 7 * s);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final metric in path.computeMetrics()) {
      canvas.drawPath(metric.extractPath(0, metric.length * t), paint);
    }
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color;
}

/// Light running along the receiving line while bytes come in (decided A,
/// 2026-12-16): the size of the file is not known until it ends, so this
/// says "moving", not how far. A plain line with reduce motion.
class _Feed extends StatefulWidget {
  const _Feed();

  @override
  State<_Feed> createState() => _FeedState();
}

class _FeedState extends State<_Feed> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      unawaited(_controller.repeat());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: DecoratedBox(
      decoration: const BoxDecoration(color: AppColors.line),
      child: LayoutBuilder(
        builder: (context, box) {
          if (AppMotion.reduced(context)) return const SizedBox.expand();
          final glow = box.maxWidth * 0.3;
          return AnimatedBuilder(
            animation: _controller,
            builder: (_, child) => Transform.translate(
              offset: Offset(
                -glow + (box.maxWidth + glow) * _controller.value,
                0,
              ),
              child: child,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: math.max(glow, 1),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0x009C9A96),
                        AppColors.textMuted,
                        Color(0x009C9A96),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ),
  );
}

/// The kept file: the check draws in a circle, then the name, model, size
/// and how long it took rise in one after another.
class _Done extends StatelessWidget {
  const _Done({super.key, required this.result, required this.seconds});

  final BleBackupResult result;
  final int seconds;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: Column(
        spacing: AppSpacing.sm,
        children: [
          Arrive(
            child: Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.surfaceRaised,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: const _DrawnCheck(
                size: 28,
                color: AppColors.success,
                delay: Duration(milliseconds: 160),
              ),
            ),
          ),
          const Reveal(
            index: 1,
            child: Text(
              '백업을 받았습니다',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
          ),
          Reveal(
            index: 2,
            child: Text(
              p.basename(result.file.path),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Reveal(
            index: 3,
            child: Text(
              [
                BleBackupSheet.cameraName(result.model),
                formatBytes(result.size),
                '$seconds초',
              ].join(' · '),
              style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}
