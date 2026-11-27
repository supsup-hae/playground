import 'dart:io';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/slot_backup_store.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/ui/formats.dart';

/// Picks a backup to restore from [files] (newest first): each row shows
/// when, why, and which of C1–C7 had a name. Returns the file, or null when
/// closed (`design/canvas/SystemScreens.dc.html` RESTORE).
Future<File?> showRestoreDialog(
  BuildContext context,
  SlotBackupStore store,
  List<File> files,
) => showAppDialog<File>(
  context: context,
  builder: (_) => _RestoreDialog(store: store, files: files),
);

typedef _Row = ({File file, SlotBackup? backup});

class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog({required this.store, required this.files});

  final SlotBackupStore store;
  final List<File> files;

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  /// Backups listed; older ones are rarely what anyone restores.
  static const _shown = 30;

  late final Future<List<_Row>> _rows;
  File? _picked;

  @override
  void initState() {
    super.initState();
    _rows = _load();
  }

  Future<_Row> _read(File file) async {
    try {
      return (file: file, backup: await widget.store.load(file));
    } on FormatException {
      return (file: file, backup: null);
    } on FileSystemException {
      return (file: file, backup: null);
    }
  }

  Future<List<_Row>> _load() async {
    // Future.wait always completes later, so setState never runs in build.
    final rows = await Future.wait(widget.files.take(_shown).map(_read));
    // The newest readable backup is picked first.
    if (mounted) {
      setState(
        () => _picked = rows.where((r) => r.backup != null).firstOrNull?.file,
      );
    }
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    // Its own width and no card shadow: the plate card is the frame.
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: 480),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: PlateCard(
          title: 'RESTORE',
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: FutureBuilder(
                  future: _rows,
                  builder: (context, snapshot) => switch (snapshot.data) {
                    null => const Padding(
                      padding: EdgeInsets.all(AppSpacing.xl),
                      child: Center(child: BrandSpinner(size: 28)),
                    ),
                    [] => const Padding(
                      padding: EdgeInsets.all(AppSpacing.lg),
                      child: Text(
                        '백업 없음',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                    final rows => ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(AppSpacing.xs),
                      children: [for (final row in rows) _row(row)],
                    ),
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.divider)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: AppSpacing.sm,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('닫기'),
                    ),
                    FilledButton(
                      onPressed: _picked == null
                          ? null
                          : () => Navigator.pop(context, _picked),
                      child: const Text('사용자 설정 복원'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(_Row row) {
    final backup = row.backup;
    final on = backup != null && row.file.path == _picked?.path;
    final color = on ? AppColors.onChip : AppColors.text;
    final content = Container(
      constraints: BoxConstraints(
        minHeight: AppBreakpoints.tapHeight(context, 44),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      decoration: pickedRow(on: on),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          SizedBox(
            width: 104,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                backup == null
                    ? row.file.uri.pathSegments.last
                    : formatMonthDayTime(backup.createdAt.toLocal()),
                style: TextStyle(
                  fontFamily: AppType.dialFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: backup == null ? AppColors.textDim : color,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              backup == null ? '읽을 수 없음' : backup.reason ?? backup.model,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                color: backup == null ? AppColors.textDim : AppColors.textMuted,
              ),
            ),
          ),
          if (backup != null)
            SlotDots([
              for (var slot = 1; slot <= 7; slot++)
                backup.slots.any((s) => s.slot == slot && s.name.isNotEmpty),
            ]),
        ],
      ),
    );
    if (backup == null) return content;
    return Semantics(
      container: true,
      button: true,
      selected: on,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => setState(() => _picked = row.file),
        child: content,
      ),
    );
  }
}
