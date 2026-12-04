import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';

/// Asks before edits not saved yet are thrown away. True to throw them away.
Future<bool> confirmDiscard(BuildContext context) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('저장하지 않은 변경을 버릴까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('계속 수정'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('버리기'),
          ),
        ],
      ),
    ) ??
    false;

/// While [dirty], the back button and the edge swipe ask [confirmDiscard]
/// before the page closes. `Navigator.pop` (after a save) still closes it.
class DiscardGuard extends StatelessWidget {
  const DiscardGuard({super.key, required this.dirty, required this.child});

  final bool dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || !await confirmDiscard(context)) return;
      if (context.mounted) Navigator.of(context).pop();
    },
    child: child,
  );
}
