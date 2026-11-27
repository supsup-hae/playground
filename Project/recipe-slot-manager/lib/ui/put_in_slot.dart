import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_badge.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';

/// Row of the slot picker. Tests find it by slot number.
ValueKey<String> putInSlotKey(int slot) => ValueKey('put-in-slot-$slot');

/// Writes [values] under [name] to a slot the user picks, straight from a
/// recipe or a photo. Connects first when needed, backs the camera up before
/// writing and reads back afterwards, like the slot screen does.
Future<void> putInSlot(
  BuildContext context,
  CameraSession session, {
  required String name,
  required Map<String, double> values,
}) async {
  if (session.busy) {
    showSaveFailure(context, big: 'USB', reason: CameraSession.busyMessage);
    return;
  }
  if (!session.connected) await session.connect();
  // Connected but not read (an earlier job failed): read now.
  if (session.connected && session.lastSlots == null) {
    await session.run('읽기', session.readSlots);
  }
  if (!context.mounted) return;
  final slots = session.lastSlots;
  if (slots == null) {
    if (connectFailureShown(context, session)) return;
    showSaveFailure(
      context,
      big: 'USB',
      // Another job (an automatic connect) may still be running.
      reason: session.busy ? CameraSession.busyMessage : '카메라를 연결하지 못했습니다',
    );
    return;
  }
  final slot = await showAppDialog<int>(
    context: context,
    builder: (_) => _SlotPicker(slots: slots, values: values),
  );
  if (slot == null || !context.mounted) return;
  await _write(context, session, slot, fitPresetName(name.trim()), values);
}

Future<void> _write(
  BuildContext context,
  CameraSession session,
  int slot,
  String name,
  Map<String, double> values,
) async {
  var written = name;
  var started = false;
  String? problem;
  final failure = await session.run('C$slot에 저장', () async {
    final fresh = await session.backupFromCamera(reason: 'C$slot 저장 전');
    final current = fresh.firstWhere((s) => s.slot == slot);
    final target = encodeValues(name, values, base: current);
    written = target.name;
    started = true;
    final results = [await session.camera.writeSlot(target, current: current)];
    session.logWriteWarnings(results);
    problem = session.checkWrite(results, await session.readSlots());
  });
  if (!context.mounted) return;
  final reason = failure ?? problem;
  if (reason == null) {
    showSavePopup(context, big: 'C$slot', slots: [slot], names: [written]);
    return;
  }
  showSaveFailure(
    context,
    big: 'C$slot',
    slot: slot,
    name: written,
    reason: stoppedWriteReason(
      reason,
      failure != null && started ? [slot] : [],
    ),
    onRetry: () async {
      // A failed write drops the link, so a retry connects again first.
      if (!session.connected) await session.connect();
      if (!context.mounted) return;
      if (session.connected) {
        await _write(context, session, slot, name, values);
      } else {
        showSaveFailure(context, big: 'USB', reason: '카메라에 다시 연결하지 못했습니다');
      }
    },
  );
}

class _SlotPicker extends StatefulWidget {
  const _SlotPicker({required this.slots, required this.values});

  final List<SlotSnapshot> slots;
  final Map<String, double> values;

  @override
  State<_SlotPicker> createState() => _SlotPickerState();
}

/// The badges pop in from C1 to C7, the way the dots light up on the dial
/// loader.
class _SlotPickerState extends State<_SlotPicker>
    with SingleTickerProviderStateMixin {
  static const _step = 60;

  late final _controller = AnimationController(vsync: this);

  List<SlotSnapshot> get slots => widget.slots;
  Map<String, double> get values => widget.values;

  int get _total => AppMotion.move.inMilliseconds + _step * (slots.length - 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.of(context, AppMotion.move) == Duration.zero) {
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller
        ..duration = Duration(milliseconds: _total)
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Animation<double> _pop(int index) {
    final start = _step * index / _total;
    return CurvedAnimation(
      parent: _controller,
      curve: Interval(
        start,
        start + AppMotion.move.inMilliseconds / _total,
        curve: AppMotion.spring,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Same frame as the restore dialog: a plate card on a clear dialog.
    // Its own width and no card shadow: the plate card is the frame, not the
    // theme's narrow popup card.
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: 360),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: PlateCard(
          title: 'SAVE TO',
          child: Material(
            type: MaterialType.transparency,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              children: [
                for (final (index, slot) in slots.indexed)
                  _row(context, slot, _pop(index)),
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('닫기'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, SlotSnapshot slot, Animation<double> pop) {
    final camera = decodeSlotAll(slot);
    final changed = fieldChanges(camera, values).length;
    final film = filmOf(camera);
    return InkWell(
      key: putInSlotKey(slot.slot),
      onTap: () => Navigator.of(context).pop(slot.slot),
      child: Container(
        constraints: const BoxConstraints(minHeight: AppBreakpoints.phoneTap),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            ScaleTransition(
              scale: pop,
              child: SlotBadge(slot: slot.slot),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slot.name.isEmpty ? '이름 없는 설정' : slot.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (film.isNotEmpty)
                    Text(
                      film,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              changed == 0 ? '같음' : '변경 $changed개',
              style: AppType.numeric.copyWith(
                fontSize: 12,
                color: changed == 0 ? AppColors.textDim : AppColors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
