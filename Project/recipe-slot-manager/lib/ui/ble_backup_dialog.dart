import 'dart:async';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/ble/ble_backup.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/formats.dart';

/// Reads the camera's settings backup over Bluetooth (phase 7a, Android)
/// and shows where it is, then the file kept or why it stopped. Read only:
/// nothing is written to the camera.
Future<void> showBleBackupDialog(
  BuildContext context,
  BleBackupReader reader,
) => showAppDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => BleBackupDialog(reader: reader),
);

class BleBackupDialog extends StatefulWidget {
  const BleBackupDialog({super.key, required this.reader});

  static const closeKey = ValueKey('ble-backup-close');

  final BleBackupReader reader;

  static String stepLabel(BleStep step) => switch (step) {
    BleStep.searching => '카메라 찾는 중',
    BleStep.connecting => '연결 중',
    BleStep.pairing => '페어링 중 · 카메라와 휴대폰의 번호를 확인하세요',
    BleStep.registering => '카메라에 등록 중',
    BleStep.waiting => '카메라가 백업을 준비하는 중',
    BleStep.receiving => '받는 중',
  };

  @override
  State<BleBackupDialog> createState() => _BleBackupDialogState();
}

class _BleBackupDialogState extends State<BleBackupDialog> {
  var _step = BleStep.searching;
  int? _received;
  BleBackupResult? _result;
  String? _error;

  bool get _done => _result != null || _error != null;

  @override
  void initState() {
    super.initState();
    unawaited(_run());
  }

  Future<void> _run() async {
    try {
      final result = await widget.reader.read(
        onStep: (step, {received}) {
          if (mounted) {
            setState(() {
              _step = step;
              _received = received;
            });
          }
        },
      );
      if (mounted) setState(() => _result = result);
    } on BleBackupError catch (e) {
      widget.reader.log.add('블루투스 백업 실패 (${e.code}): ${e.message}');
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_result case final result?) {
      body = _line(
        AppIcons.check,
        '${p.basename(result.file.path)}\n'
        '${result.model} · ${formatBytes(result.size)}',
      );
    } else if (_error case final error?) {
      body = _line(AppIcons.warningCircle, error, color: AppColors.danger);
    } else {
      final received = _received;
      body = Row(
        spacing: AppSpacing.md,
        children: [
          const BrandSpinner(size: 28, label: '블루투스로 받는 중'),
          Expanded(
            child: Text(
              [
                BleBackupDialog.stepLabel(_step),
                if (received != null) formatBytes(received),
              ].join(' · '),
            ),
          ),
        ],
      );
    }
    // Back closes it only once the read has ended: the link stays the
    // camera's until then.
    return PopScope(
      canPop: _done,
      child: AlertDialog(
        title: const Text('블루투스로 백업 읽기'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.fade),
            child: KeyedSubtree(key: ValueKey(_done), child: body),
          ),
        ),
        actions: [
          if (_done)
            TextButton(
              key: BleBackupDialog.closeKey,
              onPressed: () => Navigator.pop(context),
              child: const Text('닫기'),
            ),
        ],
      ),
    );
  }

  Widget _line(IconData icon, String text, {Color? color}) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.sm,
    children: [
      Icon(icon, size: 20, color: color),
      Expanded(child: Text(text)),
    ],
  );
}
