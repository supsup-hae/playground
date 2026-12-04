import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';

/// Key of the "저장" button in [confirmLoadoutWrite].
const confirmLoadoutKey = ValueKey('confirm-loadout-write');

/// Asks before [loadout] is written to C1–C7 without the compare screen
/// (the set card and the camera screen's "more" menu; decisions.md C1). The
/// slots that get a recipe are listed; the others keep what they hold. True
/// to write. The compare screen does not ask: it already shows the change.
Future<bool> confirmLoadoutWrite(
  BuildContext context, {
  required Loadout loadout,
  required List<Recipe?> recipes,
}) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('"${loadout.name}" 세트를 카메라에 저장'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < recipes.length; i++)
              if (recipes[i] case final recipe?)
                Text('C${i + 1}  ${recipe.name}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            key: confirmLoadoutKey,
            onPressed: () => Navigator.pop(context, true),
            child: const Text('저장'),
          ),
        ],
      ),
    ) ==
    true;

/// What a set save left behind: C1–C7 as read back, and how long the write
/// took.
typedef LoadoutSaved = ({List<SlotSnapshot> after, Duration elapsed});

/// Writes [loadout] to C1–C7: connects when needed, backs the camera up,
/// writes the slots that hold a recipe, reads back and shows the save popup
/// (or the failure). Records the place afterwards. Null when the write did
/// not finish; a value the camera refused still returns what was read back.
///
/// The set card, the camera screen and the compare screen all save this way.
Future<LoadoutSaved?> saveLoadout(
  BuildContext context, {
  required CameraSession session,
  required LibraryStore library,
  required Loadout loadout,
  PlaceLogger? placeLogger,
  void Function(int slot)? onSlot,
}) async {
  final recipes = library.slotRecipes(loadout);
  // Nothing to write: no backup, no location prompt, no place record.
  if (recipes.every((r) => r == null)) {
    showSaveFailure(
      context,
      big: 'C1–C7',
      name: loadout.name,
      reason: '세트에 레시피가 없습니다',
    );
    return null;
  }
  // The location prompt comes before writing; a refusal still saves.
  await placeLogger?.prepare();
  if (!session.connected) await session.connect();
  if (!context.mounted) return null;
  if (!session.connected) {
    if (connectFailureShown(context, session)) return null;
    showSaveFailure(
      context,
      big: 'USB',
      name: loadout.name,
      // Another job (an automatic connect) may still be running.
      reason: session.busy ? CameraSession.busyMessage : '카메라를 연결하지 못했습니다',
    );
    return null;
  }
  LoadoutSaved? saved;
  String? problem;
  final touched = <int>[];
  final failure = await session.run('카메라에 저장', () async {
    final fresh = await session.backupFromCamera(
      reason: '세트 "${loadout.name}" 저장 전',
    );
    final targets = [
      for (var i = 0; i < fresh.length; i++)
        switch (recipes[i]) {
          final recipe? => encodeValues(
            recipe.name,
            recipe.values,
            base: fresh[i],
          ),
          null => fresh[i],
        },
    ];
    final watch = Stopwatch()..start();
    final results = await session.camera.writeSlots(
      targets,
      current: fresh,
      onSlot: (slot) {
        touched.add(slot);
        onSlot?.call(slot);
      },
    );
    watch.stop();
    session.logWriteWarnings(results);
    final after = await session.readSlots();
    problem = session.checkWrite(results, after);
    saved = (after: after, elapsed: watch.elapsed);
  });
  if (failure ?? problem case final reason?) {
    if (context.mounted) {
      showSaveFailure(
        context,
        big: 'C1–C7',
        name: loadout.name,
        reason: stoppedWriteReason(reason, failure == null ? [] : touched),
        onRetry: () {
          // saveLoadout connects again when the failure dropped the link.
          if (!context.mounted) return;
          unawaited(
            saveLoadout(
              context,
              session: session,
              library: library,
              loadout: loadout,
              placeLogger: placeLogger,
            ),
          );
        },
      );
    }
    return saved;
  }
  // Only slots with a recipe were written, so only their dots light.
  final written = [
    for (var i = 0; i < recipes.length; i++)
      if (recipes[i] case final recipe?) (slot: i + 1, name: recipe.name),
  ];
  if (context.mounted && written.isNotEmpty) {
    showSavePopup(
      context,
      big: written.length <= 3
          ? written.map((w) => 'C${w.slot}').join('  ')
          : 'C1–C7',
      slots: [for (final w in written) w.slot],
      names: [for (final w in written) w.name],
      done: '저장 완료 · 되돌리려면 카메라 탭 ⋯ › 백업에서 복원',
    );
  }
  // The record may wait for a location fix, so it is not awaited.
  unawaited(
    placeLogger?.record(
      loadout: loadout,
      slots: [for (final recipe in recipes) recipe?.name],
      model: session.model,
    ),
  );
  return saved;
}

/// [reason] for a write that stopped partway: which slots may have changed
/// on the camera ([touched]) and how to undo it. Every write path uses it.
String stoppedWriteReason(String reason, Iterable<int> touched) => [
  reason,
  if (touched.isNotEmpty) ...[
    '바뀌었을 수 있는 슬롯: ${touched.map((s) => 'C$s').join(', ')}',
    '카메라 탭 ⋯ › 백업에서 복원으로 저장 전 상태로 되돌릴 수 있습니다',
  ],
].join('\n');

/// Whether the shell already shows why the camera could not be reached
/// (`ConnectingVeil`), so a save failure popup would say it twice. Pages
/// pushed over the shell cover that notice and still get the popup.
bool connectFailureShown(BuildContext context, CameraSession session) =>
    session.connectFailure != null &&
    (ModalRoute.of(context)?.isFirst ?? false);
