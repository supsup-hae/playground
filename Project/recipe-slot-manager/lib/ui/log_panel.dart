import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/formats.dart';

/// The work log above the bottom bar: folded to its latest line, and tapped
/// open to show recent lines above it (`design/canvas/SystemScreens.dc.html`).
class LogPanel extends StatefulWidget {
  const LogPanel({super.key, required this.log, this.quiet = false});

  final CameraLog log;

  /// Phones: the panel takes no room until something failed. The failure
  /// line shows by itself and is tapped open like the folded line.
  final bool quiet;

  static const panelKey = ValueKey('log-panel');
  static const copyKey = ValueKey('log-copy');

  @override
  State<LogPanel> createState() => _LogPanelState();
}

class _LogPanelState extends State<LogPanel> {
  static const _openHeight = 190.0;
  static const _shown = 30;

  var _open = false;

  /// All kept lines (not only those shown) to the clipboard, for a bug
  /// report.
  Future<void> _copy() async {
    final log = widget.log;
    await Clipboard.setData(ClipboardData(text: log.text));
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text('기록 ${log.entries.length}줄을 복사했습니다')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A failure line comes up from the bottom bar rather than popping in.
    return AnimatedSize(
      duration: AppMotion.of(context, AppMotion.coverIn),
      curve: AppMotion.ease,
      alignment: Alignment.bottomCenter,
      child: ListenableBuilder(
        listenable: widget.log,
        builder: (context, _) {
          final entries = widget.log.entries;
          final latest = entries.lastOrNull;
          final failed =
              latest != null &&
              LogLine(time: latest.$1, message: latest.$2).failed;
          if (widget.quiet && !_open && !failed) return const SizedBox.shrink();
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_open)
                Container(
                  constraints: const BoxConstraints(maxHeight: _openHeight),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.line)),
                  ),
                  child: Stack(
                    children: [
                      Semantics(
                        label: '작업 기록',
                        child: ListView(
                          // Newest next to the folded line.
                          reverse: true,
                          shrinkWrap: true,
                          // Room on the right for the copy button and a gap.
                          padding: const EdgeInsets.fromLTRB(
                            0,
                            AppSpacing.xs,
                            AppBreakpoints.iconSide + AppSpacing.sm,
                            AppSpacing.xs,
                          ),
                          children: [
                            for (final (time, message)
                                in entries.reversed.skip(1).take(_shown))
                              LogLine(time: time, message: message, wrap: true),
                          ],
                        ),
                      ),
                      Positioned(
                        top: AppSpacing.xs,
                        right: AppSpacing.xs,
                        child: AppIconButton(
                          key: LogPanel.copyKey,
                          label: '기록 복사',
                          onPressed: entries.isEmpty ? null : _copy,
                          icon: const Icon(AppIcons.clipboardText, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              Semantics(
                button: true,
                label: _open ? '작업 기록 접기' : '작업 기록 펼치기',
                child: InkWell(
                  key: LogPanel.panelKey,
                  onTap: () => setState(() => _open = !_open),
                  child: Container(
                    constraints: BoxConstraints(
                      minHeight: AppBreakpoints.tapHeight(context, 30),
                    ),
                    alignment: Alignment.centerLeft,
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      border: Border(top: BorderSide(color: AppColors.line)),
                    ),
                    child: latest == null
                        ? null
                        : LogLine(time: latest.$1, message: latest.$2),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One log line: time, a green or red dot, the message.
class LogLine extends StatelessWidget {
  const LogLine({
    super.key,
    required this.time,
    required this.message,
    this.wrap = false,
  });

  final DateTime time;
  final String message;

  /// Opened log lines wrap; the folded last line stays one line.
  final bool wrap;

  /// Determines the status dot color from failure keywords in [message].
  Color get dotColor =>
      _failWords.any(message.contains) ? AppColors.accent : AppColors.success;

  static const _failWords = ['실패', '끊겼', '끊김', '거부', '불일치'];

  bool get failed => dotColor == AppColors.accent;

  @override
  Widget build(BuildContext context) {
    final line = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          Text(
            formatTime(time),
            style: const TextStyle(
              fontFamily: AppType.dialFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              fontFeatures: [FontFeature.tabularFigures()],
              color: AppColors.textDim,
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 6),
          ),
          Expanded(
            child: Text(
              message,
              maxLines: wrap ? null : 1,
              overflow: wrap ? null : TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
    // The dot colour alone does not reach screen readers.
    return failed ? Semantics(label: '실패', child: line) : line;
  }
}
