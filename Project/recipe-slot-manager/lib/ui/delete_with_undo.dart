import 'dart:io';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// How long a delete can be undone.
const undoTime = Duration(seconds: 5);

/// Recipe and loadout delete: asks once more, deletes, closes the page (when
/// [close]) and offers "되돌리기" for [undoTime]
/// (`design/canvas/SystemScreens.dc.html`).
Future<void> deleteWithUndo(
  BuildContext context, {
  required String name,
  required Future<void> Function() delete,
  required Future<void> Function() restore,
  bool close = true,
}) async {
  final sure = await showAppDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('"$name" 삭제'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('취소'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.chip,
            foregroundColor: AppColors.onChip,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('삭제'),
        ),
      ],
    ),
  );
  if (sure != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context);
  // A screen reader needs time to reach "되돌리기", so the bar stays.
  final keep = MediaQuery.accessibleNavigationOf(context);
  void tell(String text) =>
      messenger.showSnackBar(SnackBar(content: Text(text)));
  try {
    await delete();
  } on FileSystemException catch (e) {
    // The page stays open: nothing was deleted.
    return tell('삭제하지 못했습니다: ${e.message}');
  }
  // An editor shown beside its list has no page of its own to close.
  if (close) navigator.pop();
  messenger.showSnackBar(
    SnackBar(
      duration: undoTime,
      persist: keep,
      content: Text('"$name" 항목을 삭제했습니다'),
      action: SnackBarAction(
        label: '되돌리기',
        onPressed: () async {
          try {
            await restore();
          } on FileSystemException catch (e) {
            tell('되돌리지 못했습니다: ${e.message}');
          }
        },
      ),
    ),
  );
}
