import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';

/// How long a delete can be undone.
const undoTime = Duration(seconds: 5);

/// Recipe and loadout delete: asks once more, deletes, closes the page and
/// offers "되돌리기" for [undoTime] (`design/canvas/SystemScreens.dc.html`).
Future<void> deleteWithUndo(
  BuildContext context, {
  required String name,
  required Future<void> Function() delete,
  required Future<void> Function() restore,
}) async {
  final sure = await showDialog<bool>(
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
            foregroundColor: Colors.white,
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
  await delete();
  navigator.pop();
  messenger.showSnackBar(
    SnackBar(
      duration: undoTime,
      persist: false,
      content: Text('"$name" 삭제함'),
      action: SnackBarAction(label: '되돌리기', onPressed: restore),
    ),
  );
}
