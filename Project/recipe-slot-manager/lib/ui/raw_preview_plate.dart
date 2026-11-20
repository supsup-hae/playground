import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/raw_developer.dart';
import 'package:recipe_slot_manager/design/before_after.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/file_pick.dart' as pick;

/// PREVIEW plate of the recipe editor: develops the RAF on the camera with
/// the values being edited, saved or not, so a change can be seen without
/// going to the RAW screen and picking the recipe again.
class RawPreviewPlate extends StatefulWidget {
  const RawPreviewPlate({
    super.key,
    required this.session,
    required this.developer,
    required this.values,
    this.before,
    this.pickRaf = pick.pickRaf,
  });

  final CameraSession session;

  /// Shared with the RAW screen, so a RAF sent there is used here too.
  final RawDeveloper developer;

  /// The values to develop with, read when the button is pressed.
  final Map<String, double> Function() values;

  /// The saved values. When they differ from [values], both are developed
  /// and shown under one comparing line.
  final Map<String, double> Function()? before;
  final Future<pick.PickedFile?> Function() pickRaf;

  static const resultKey = ValueKey('raw-preview-result');

  @override
  State<RawPreviewPlate> createState() => _RawPreviewPlateState();
}

/// The connect button shown in place of the RAF picker without a camera.
const connectCameraText = '카메라 연결';

/// What stands where the RAF's name goes while none is sent.
String rafStateText(bool connected) =>
    connected ? '현상할 RAF 파일을 선택하세요' : '카메라를 연결하면 현상할 수 있습니다';

/// Width the result is decoded at; see the RAW screen.
const _previewWidth = 2048;

class _RawPreviewPlateState extends State<RawPreviewPlate> {
  Uint8List? _result;

  /// The same RAF developed with the saved values, when they differ.
  Uint8List? _before;

  /// The values [_result] was developed with.
  Map<String, double>? _developed;

  CameraSession get _session => widget.session;

  void _tell(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _loadRaf() async {
    if (!_session.connected) return _tell('카메라를 먼저 연결하세요');
    final file = await widget.pickRaf();
    if (file == null || !mounted) return;
    setState(() => _result = null);
    final failure = await _session.run(
      'RAF 보내기',
      () => widget.developer.loadRaf(file.bytes, name: file.name),
    );
    if (!mounted) return;
    if (failure != null) _tell(failure);
    setState(() {});
  }

  Future<void> _develop() async {
    final values = Map<String, double>.of(widget.values());
    final saved = widget.before?.call();
    Uint8List? jpeg;
    Uint8List? before;
    final failure = await _session.run('현상', () async {
      if (saved != null && !mapEquals(saved, values)) {
        before = await widget.developer.develop(saved);
      }
      jpeg = await widget.developer.develop(values);
    });
    if (!mounted) return;
    if (failure != null) _tell(failure);
    setState(() {
      _result = jpeg;
      _before = jpeg == null ? null : before;
      _developed = jpeg == null ? null : values;
    });
  }

  Widget _image(Uint8List bytes, Key? key) => Image.memory(
    bytes,
    key: key,
    cacheWidth: _previewWidth,
    fit: BoxFit.contain,
    errorBuilder: (_, _, _) => const Padding(
      padding: EdgeInsets.all(AppSpacing.lg),
      child: Text('이미지를 열 수 없습니다'),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final busy = _session.busy;
        final connected = _session.connected;
        final raf = widget.developer.rafName;
        final result = _result;
        final stale = result != null && !mapEquals(_developed, widget.values());
        return PlateCard(
          title: 'PREVIEW',
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                if (result != null)
                  // A result for older values is dimmed, not hidden.
                  AnimatedOpacity(
                    opacity: stale ? 0.5 : 1,
                    duration: AppMotion.of(context, AppMotion.fade),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      child: switch (_before) {
                        null => _image(result, RawPreviewPlate.resultKey),
                        final before => BeforeAfter(
                          beforeLabel: '저장된 설정',
                          afterLabel: '현재 설정',
                          before: _image(before, null),
                          after: _image(result, RawPreviewPlate.resultKey),
                        ),
                      },
                    ),
                  ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    Text(
                      stale
                          ? '설정이 바뀌었습니다. 다시 현상해 확인하세요'
                          : raf ?? rafStateText(connected),
                      style: TextStyle(
                        color: stale ? AppColors.accent : AppColors.textMuted,
                      ),
                    ),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        // The camera develops the RAF, so it comes first.
                        if (!connected)
                          StateIcon(
                            icon: AppIcons.plugs,
                            label: connectCameraText,
                            busy: busy,
                            onPressed: busy ? null : _session.connect,
                          )
                        else
                          StateIcon(
                            icon: AppIcons.folderOpen,
                            label: raf == null ? 'RAF 고르기' : '다른 RAF 고르기',
                            onPressed: busy ? null : _loadRaf,
                          ),
                        FilledButton.icon(
                          onPressed: busy || !widget.developer.rafLoaded
                              ? null
                              : _develop,
                          icon: const MotionIcon(AppIcons.aperture, size: 18),
                          label: const Text('현재 설정으로 현상'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
