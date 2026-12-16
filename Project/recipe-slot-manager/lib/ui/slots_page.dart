import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/ble/ble_backup.dart';
import 'package:recipe_slot_manager/ble/ble_link.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/state_icon.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/library/camera_save.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/fuji_camera.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/ble_backup_sheet.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';
import 'package:recipe_slot_manager/ui/restore_dialog.dart';
import 'package:recipe_slot_manager/ui/settings_plates.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:recipe_slot_manager/ui/waiting_slots.dart';

/// 사용자 설정(C1–C7): 슬롯을 골라 값을 묶음별로 보고, 값을 바꾸거나 저장한 레시피로 바꿔
/// 카메라에 쓴다. 백업에서 복원도 여기서 한다.
class SlotsPage extends StatefulWidget {
  const SlotsPage({
    super.key,
    required this.session,
    required this.library,
    this.placeLogger,
    this.bluetooth,
    this.bluetoothCamera,
  });

  /// Records where a set was saved from the set row.
  final PlaceLogger? placeLogger;

  /// Reads the settings backup over Bluetooth while no camera is on USB
  /// (phase 7a). Null hides it; the app passes one on Android only.
  final BleLink? bluetooth;

  /// The camera's name while the Bluetooth link is open, for the camera bar.
  final ValueNotifier<String?>? bluetoothCamera;

  /// A set in the row above the slots. Tests find it by set id.
  static ValueKey<String> loadoutKey(String id) => ValueKey('slot-set-$id');

  final CameraSession session;
  final LibraryStore library;

  /// 슬롯 고르기 칸(넓으면 왼쪽 줄, 좁으면 위쪽 탭). 시험에서 찾는다.
  static ValueKey<String> slotKey(int slot) => ValueKey('slot-pick-$slot');

  /// 값 줄. 시험에서 찾는다.
  static ValueKey<String> rowKey(String fieldId) =>
      ValueKey('slot-row-$fieldId');

  static const recipeMenuKey = ValueKey('slot-recipe-menu');
  static const rereadKey = ValueKey('slots-reread');
  static const moreKey = ValueKey('slots-more');
  static const keepAllKey = ValueKey('slots-keep-all');
  static const saveAsSetKey = ValueKey('slots-save-as-set');
  static const keepSlotKey = ValueKey('slots-keep-slot');

  /// The "C1–C7 전체" block under the slot cards on wide windows (A3) and
  /// its two buttons, the same actions as the "more" menu's.
  static const wholeKey = ValueKey('slots-whole');
  static const wholeKeepAllKey = ValueKey('slots-whole-keep-all');
  static const wholeSaveAsSetKey = ValueKey('slots-whole-save-as-set');

  /// The camera tab's own width from which the slots are cards with the
  /// "C1–C7 전체" block under them (A3).
  static const cardsWidth = AppBreakpoints.wide;

  /// The slot cards' column on wide windows.
  static const cardsSideWidth = 380.0;

  /// 왼쪽 슬롯 줄을 두는 폭. 좁으면 위쪽 탭으로 바꾼다.
  static const _columnWidth = AppBreakpoints.split;

  @override
  State<SlotsPage> createState() => _SlotsPageState();
}

class _SlotsPageState extends State<SlotsPage> {
  List<SlotSnapshot> _slots = const [];
  var _selected = 1;

  /// 슬롯 번호 → 카메라에 아직 쓰지 않은 값(필드 → 값). 카메라 값과 같은 값은 두지 않는다.
  final _pending = <int, Map<String, double>>{};

  /// 슬롯 번호 → 바꿔 넣은 레시피 이름. 쓸 때 슬롯 이름이 된다.
  final _names = <int, String>{};

  /// 묶음 이름 → 고른 값 줄(필드).
  final _picked = <String, String>{};

  /// Phones: the picked slot's editor is open over the C1–C7 list.
  var _editing = false;

  /// The slot the camera is writing now, and the slots the last write
  /// finished: the dot track blinks on the one and ripples once on these.
  int? _writing;
  final _done = <int>{};

  void _startWriting() => setState(() {
    _writing = null;
    _done.clear();
  });

  void _writingSlot(int slot) {
    if (!mounted) return;
    setState(() {
      if (_writing case final last?) _done.add(last);
      _writing = slot;
    });
  }

  /// Ends a write: the last slot joins [_done] when it [finished].
  void _endWriting({required bool finished}) {
    if (!mounted) return;
    setState(() {
      if (_writing case final last? when finished) _done.add(last);
      if (!finished) _done.clear();
      _writing = null;
    });
  }

  /// 슬롯 번호 → 카메라 값. 지금 의미 없는 필드도 둔다(설정을 바꿔 볼 때 보이도록).
  var _camera = <int, Map<String, double>>{};

  /// 화면의 슬롯을 읽은 카메라 기종. 다른 카메라면 쓰지 않은 변경을 버린다.
  String? _readModel;

  CameraSession get _session => widget.session;

  /// Runs [action] through [_session]. When a write fails midway, camera values
  /// may diverge from the UI, so [clearSlotsIf] clears [_slots] to force a
  /// fresh read. Returns the failure message, or null on success.
  Future<String?> _run(
    String label,
    Future<void> Function() action, {
    bool Function()? clearSlotsIf,
  }) async {
    final failure = await _session.run(label, action);
    if (!mounted || failure == null) return failure;
    ShutterScope.maybeOf(context)?.fail();
    if (clearSlotsIf?.call() ?? false) setState(() => _slots = const []);
    return failure;
  }

  Future<void> _readAll() => _run('읽기', _reload);

  /// The session's read this screen last took in.
  List<SlotSnapshot>? _adopted;

  @override
  void initState() {
    super.initState();
    _session.addListener(_adoptRead);
    _adoptRead();
    if (widget.bluetooth != null) unawaited(_loadLastBle());
  }

  /// The Bluetooth card's second line: when the last backup came in and
  /// how big it is.
  String? _lastBle;

  Future<void> _loadLastBle() async {
    final file = await latestBleBackup(_session.backups.directory);
    if (file == null) return;
    final at = await file.lastModified();
    final size = await file.length();
    final now = DateTime.now();
    final day = DateUtils.isSameDay(at, now) ? '오늘' : '${at.month}월 ${at.day}일';
    if (!mounted) return;
    setState(
      () => _lastBle = '마지막 $day ${formatTime(at)} · ${formatBytes(size)}',
    );
  }

  Future<void> _readBluetooth(BleLink link) async {
    await showBleBackupSheet(
      context,
      BleBackupReader(
        link,
        directory: _session.backups.directory,
        log: _session.log,
      ),
      camera: widget.bluetoothCamera,
    );
    await _loadLastBle();
  }

  @override
  void dispose() {
    _session.removeListener(_adoptRead);
    super.dispose();
  }

  /// Shows slots the session read elsewhere (on connect, on another screen).
  void _adoptRead() {
    final slots = _session.lastSlots;
    if (slots == null || identical(slots, _adopted)) return;
    _show(slots, fromElsewhere: true);
  }

  Future<List<SlotSnapshot>> _reload() async {
    final slots = await _session.readSlots();
    if (mounted) _show(slots);
    return slots;
  }

  /// [fromElsewhere]: another screen read or wrote the camera. Edits not
  /// saved here for a slot whose contents changed were made against the old
  /// contents, so they are dropped instead of being written over the new.
  void _show(List<SlotSnapshot> slots, {bool fromElsewhere = false}) {
    _adopted = _session.lastSlots;
    final dropped = <int>[];
    setState(() {
      if (fromElsewhere) {
        final before = {for (final s in _slots) s.slot: s};
        for (final now in slots) {
          final was = before[now.slot];
          if (was == null) continue;
          if (was.name != now.name ||
              !mapEquals(decodeSlotAll(was), decodeSlotAll(now))) {
            final hadEdits =
                (_pending.remove(now.slot)?.isNotEmpty ?? false) |
                (_names.remove(now.slot) != null);
            if (hadEdits) {
              _session.log.add('C${now.slot} 카메라 값이 바뀌어 저장 전 수정값 지움');
              dropped.add(now.slot);
            }
          }
        }
      }
      final model = _session.model;
      if (model != _readModel) {
        _pending.clear();
        _names.clear();
      }
      _readModel = model;
      _slots = slots;
      _camera = {for (final s in slots) s.slot: decodeSlotAll(s)};
      if (slots.isNotEmpty && !slots.any((s) => s.slot == _selected)) {
        _selected = slots.first.slot;
      }
    });
    // The log line alone is easy to miss: the edits are gone.
    if (dropped.isNotEmpty) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            '카메라에서 ${dropped.map((s) => 'C$s').join(', ')} 값이 바뀌어 수정한 값을 지웠습니다',
          ),
        ),
      );
    }
  }

  /// 쓰기가 실패하면 세션이 연결을 끊으므로, 다시 시도는 먼저 다시 연결한다.
  Future<void> _retry(Future<void> Function() action) async {
    if (!mounted) return;
    if (!_session.connected) await _session.connect();
    if (!mounted) return;
    if (_session.connected) {
      await action();
    } else {
      showSaveFailure(context, big: 'USB', reason: '카메라에 다시 연결하지 못했습니다');
    }
  }

  /// [slot] 에 바꾼 값을 쓴다. 쓰기 전에 카메라에서 새로 읽어 백업하고, 그 값을 바탕으로 바꾼
  /// 필드만 덮는다(읽은 뒤 카메라에서 바뀐 다른 값을 지우지 않는다).
  Future<void> _writeSlot(int slot) async {
    if (_session.model != _readModel) {
      showSaveFailure(
        context,
        big: 'C$slot',
        slot: slot,
        reason: '다른 카메라가 연결되었습니다. 사용자 설정을 다시 불러오세요',
      );
      return;
    }
    // 쓰는 동안 바꾼 값은 남도록, 지금 값만 쓰고 쓴 것만 지운다.
    final written = Map<String, double>.of(_pending[slot] ?? const {});
    final rename = _names[slot];
    var name = rename ?? _snapshot(slot)?.name;
    var started = false;
    String? problem;
    _startWriting();
    final failure = await _run('C$slot에 저장', () async {
      // 형식 오류는 백업을 남기기 전에 알린다.
      if (_snapshot(slot) case final shown?) {
        encodeValues(rename ?? '', written, base: shown);
      }
      final fresh = await _session.backupFromCamera(reason: 'C$slot 저장 전');
      final current = fresh.firstWhere((s) => s.slot == slot);
      final target = encodeValues(rename ?? '', written, base: current);
      name = target.name;
      started = true;
      _writingSlot(slot);
      final result = await _session.camera.writeSlot(target, current: current);
      _forgetWritten(slot, written, rename, result);
      _session.logWriteWarnings([result]);
      problem = _session.checkWrite([result], await _reload());
    }, clearSlotsIf: () => started);
    _endWriting(finished: failure == null && problem == null);
    if (!mounted) return;
    final reason = failure ?? problem;
    if (reason == null) {
      showSavePopup(context, big: 'C$slot', slots: [slot], names: [?name]);
    } else {
      showSaveFailure(
        context,
        big: 'C$slot',
        slot: slot,
        name: name,
        reason: [
          stoppedWriteReason(reason, failure != null && started ? [slot] : []),
          // The edits stay; the screen may be empty until read again.
          if (_hasPending) '수정한 값은 그대로 남아 있습니다',
        ].join('\n'),
        onRetry: () => _retry(() => _writeSlot(slot)),
      );
    }
  }

  /// Drops from the unsaved edits what [result] left on the camera. Values
  /// the camera refused, and values changed again while writing, stay.
  void _forgetWritten(
    int slot,
    Map<String, double> sent,
    String? rename,
    SlotWriteResult result,
  ) {
    final refused = result.rejected;
    final pending = _pending[slot];
    if (pending != null) {
      for (final MapEntry(:key, :value) in sent.entries) {
        if (pending[key] == value && !refused.contains(fieldById[key]?.prop)) {
          pending.remove(key);
        }
      }
    }
    if (rename != null &&
        _names[slot] == rename &&
        !refused.contains(FujiProp.presetName)) {
      _names.remove(slot);
    }
  }

  bool get _hasPending =>
      _names.isNotEmpty || _pending.values.any((p) => p.isNotEmpty);

  Future<void> _restore() async {
    if (_hasPending) {
      final discard = await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: const Text('저장하지 않은 변경을 버리고 백업에서 복원할까요?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('버리고 복원'),
            ),
          ],
        ),
      );
      if (discard != true || !mounted) return;
    }
    final List<File> files;
    try {
      files = await _session.backups.list();
    } on FileSystemException catch (e) {
      _session.log.add('복원 실패: 백업 목록 읽기 오류 (${e.message})');
      return;
    }
    if (!mounted) return;
    final file = await showRestoreDialog(context, _session.backups, files);
    if (file == null) return;
    var writing = false;
    var restored = false;
    String? problem;
    final failure = await _run('복원', () async {
      final backup = await _session.backups.load(file);
      if (backup.model != _session.model) {
        _session.log.add(
          '백업 모델 불일치: 백업 ${backup.model}, 연결 카메라 ${_session.model}',
        );
        throw const SlotWriteException('다른 카메라의 백업입니다');
      }
      await _session.backupFromCamera(reason: '복원 전');
      writing = true;
      final results = await _session.camera.restore(backup.slots);
      restored = true;
      _pending.clear();
      _names.clear();
      _session.logWriteWarnings(results);
      problem = _session.checkWrite(results, await _reload());
    }, clearSlotsIf: () => writing);
    if (!mounted) return;
    final name = file.uri.pathSegments.last;
    if (failure ?? problem case final reason?) {
      showSaveFailure(
        context,
        big: 'C1–C7',
        name: name,
        reason: stoppedWriteReason(
          reason,
          failure != null && writing ? [for (var s = 1; s <= 7; s++) s] : [],
        ),
        onRetry: () => _retry(_restore),
      );
    } else if (restored) {
      showSavePopup(
        context,
        big: 'C1–C7',
        names: [name],
        sweep: true,
        done: '복원',
      );
    }
  }

  SlotSnapshot? _snapshot(int slot) =>
      _slots.where((s) => s.slot == slot).firstOrNull;

  Map<String, double> _cameraOf(SlotSnapshot snapshot) =>
      _camera[snapshot.slot] ?? decodeSlotAll(snapshot);

  /// 카메라 값에 아직 쓰지 않은 값을 덮은 것.
  Map<String, double> _valuesOf(SlotSnapshot snapshot) => {
    ..._cameraOf(snapshot),
    ...?_pending[snapshot.slot],
  };

  /// [snapshot] 슬롯에 쓸 것이 있는지: 이름이 바뀌었거나 카메라와 다른 값이 있다.
  bool _hasChanges(SlotSnapshot snapshot) =>
      _names.containsKey(snapshot.slot) ||
      fieldChanges(_cameraOf(snapshot), _valuesOf(snapshot)).isNotEmpty;

  void _setValue(SlotSnapshot snapshot, RecipeField field, double value) {
    final camera = _cameraOf(snapshot);
    setState(() {
      final pending = _pending.putIfAbsent(snapshot.slot, () => {});
      if (value == camera[field.id]) {
        pending.remove(field.id);
      } else {
        pending[field.id] = value;
      }
    });
  }

  /// 슬롯 값을 [recipe] 로 바꾼다. 레시피가 정하지 않은 값은 카메라 값을 그대로 둔다.
  /// 이름은 카메라 슬롯이 받는 길이로 자르고, 비었거나 지금과 같으면 바꾸지 않는다.
  void _load(SlotSnapshot snapshot, Recipe recipe) {
    final camera = _cameraOf(snapshot);
    final name = fitPresetName(recipe.name.trim());
    setState(() {
      _pending[snapshot.slot] = {
        for (final MapEntry(:key, :value) in recipe.values.entries)
          if (camera[key] != value) key: value,
      };
      if (name.isEmpty || name == snapshot.name) {
        _names.remove(snapshot.slot);
      } else {
        _names[snapshot.slot] = name;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_session, widget.library]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          if (_slots.isEmpty) return _empty();
          final wide = constraints.maxWidth >= SlotsPage._columnWidth;
          if (!wide) return _compact();
          return _wide(cards: constraints.maxWidth >= SlotsPage.cardsWidth);
        },
      ),
    );
  }

  bool get _idle => _session.connected && !_session.busy;

  /// A set as a "more" menu item, written to C1–C7 after a confirm. A set
  /// already on the camera is ticked and cannot be picked.
  PopupMenuEntry<VoidCallback> _setItem(Loadout set) {
    final recipes = widget.library.slotRecipes(set);
    // Ticked only when writing it would change nothing, names included.
    final onCamera = loadoutOnCamera(recipes, _slots, names: true);
    final empty = recipes.every((r) => r == null);
    return PopupMenuItem(
      key: SlotsPage.loadoutKey(set.id),
      enabled: !onCamera && !empty,
      value: () => _writeSet(set),
      child: Semantics(
        label: onCamera ? '${set.name}, 카메라에 있음' : '${set.name} 세트를 카메라에 저장',
        child: ExcludeSemantics(
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Icon(onCamera ? AppIcons.check : AppIcons.stack, size: 18),
              Expanded(child: Text(set.name, overflow: TextOverflow.ellipsis)),
            ],
          ),
        ),
      ),
    );
  }

  /// Writes [set] to C1–C7 once confirmed; the dot follows the slot being
  /// written.
  Future<void> _writeSet(Loadout set) async {
    final sure = await confirmLoadoutWrite(
      context,
      loadout: set,
      recipes: widget.library.slotRecipes(set),
    );
    if (!sure || !mounted) return;
    _startWriting();
    final saved = await saveLoadout(
      context,
      session: _session,
      library: widget.library,
      loadout: set,
      placeLogger: widget.placeLogger,
      onSlot: _writingSlot,
    );
    _endWriting(finished: saved != null);
  }

  /// Screen-wide actions at the right of the title: read C1–C7 again as an
  /// icon that turns while the camera works, and the rarer, harder to undo
  /// restore inside the "more" menu (button-layout.plan.md). Sets are
  /// written from the same menu (camera-screen plan B).
  List<Widget> _headActions() => [
    StateIcon(
      key: SlotsPage.rereadKey,
      icon: AppIcons.arrowsClockwise,
      label: '다시 불러오기',
      busy: _session.busy,
      onPressed: _idle ? _readAll : null,
    ),
    PopupMenuButton<VoidCallback>(
      popUpAnimationStyle: coverAnimation(context),
      key: SlotsPage.moreKey,
      tooltip: '더 보기',
      style: AppIconButton.styleOf(context),
      icon: const Icon(AppIcons.dotsThree),
      enabled: _idle,
      onSelected: (action) => action(),
      itemBuilder: (_) => [
        if (widget.library.loadouts case final sets when sets.isNotEmpty) ...[
          const PopupMenuItem(enabled: false, child: Text('카메라에 저장할 세트')),
          for (final set in sets) _setItem(set),
          const PopupMenuDivider(),
        ],
        PopupMenuItem(
          key: SlotsPage.keepAllKey,
          value: _keepAll,
          child: const Text('레시피로 모두 저장'),
        ),
        PopupMenuItem(
          key: SlotsPage.saveAsSetKey,
          value: _saveAsSet,
          child: const Text('세트로 저장'),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(value: _restore, child: const Text('백업에서 복원')),
      ],
    ),
  ];

  /// Saves [slots] (as read from the camera, not the edits waiting) to the
  /// library without copies ([saveSlotsAsRecipes]) and logs what it did.
  /// Null when the library could not be written; the reason is shown.
  Future<List<SlotSave>?> _keep(List<SlotSnapshot> slots) async {
    try {
      final saves = await saveSlotsAsRecipes(widget.library, slots);
      _session.log.add(
        '레시피로 저장: ${[for (final s in saves) 'C${s.slot} ${s.recipe.name}'].join(', ')}'
        ' (${slotSaveSummary(saves)})',
      );
      return saves;
    } on FileSystemException catch (e) {
      _session.log.add('레시피로 저장 실패: ${e.message}');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('저장하지 못했습니다: ${e.message}')));
      }
      return null;
    }
  }

  /// One slot to the library (the bookmark beside its recipe menu).
  Future<void> _keepSlot(SlotSnapshot snapshot) async {
    final saves = await _keep([snapshot]);
    final saved = saves?.firstOrNull;
    if (saved == null || !mounted) return;
    showSavePopup(
      context,
      big: saved.recipe.name,
      sans: true,
      slots: [saved.slot],
      names: [saved.recipe.name],
      done: _keptText(saved.kind),
    );
  }

  static String _keptText(LibrarySaveKind kind) => switch (kind) {
    LibrarySaveKind.kept => '이미 있는 레시피',
    LibrarySaveKind.versioned => '새 버전으로 저장',
    LibrarySaveKind.created => '레시피로 저장',
  };

  /// C1–C7 to the library at once.
  Future<void> _keepAll() async {
    final saves = await _keep(_slots);
    if (saves == null || saves.isEmpty || !mounted) return;
    showSavePopup(
      context,
      big: 'C1–C7',
      slots: [for (final s in saves) s.slot],
      names: [for (final s in saves) s.recipe.name],
      done: slotSaveSummary(saves),
    );
  }

  /// C1–C7 to the library, then a new set holding them, opened in the set
  /// editor to be named and saved.
  Future<void> _saveAsSet() async {
    final saves = await _keep(_slots);
    if (saves == null || !mounted) return;
    final now = DateTime.now();
    final set = Loadout(
      id: newRecipeId(),
      name: '카메라 ${formatDate(now)}',
      slots: [
        for (var slot = 1; slot <= FujiProp.slotCount; slot++)
          saves.where((s) => s.slot == slot).firstOrNull?.recipe.id,
      ],
      updatedAt: now.toUtc(),
    );
    await Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => LoadoutEditorPage(
          library: widget.library,
          loadout: set,
          isNew: true,
        ),
      ),
    );
    // Left without saving the set: the recipes stay in the library, and
    // saying so here keeps that from being a surprise.
    if (!mounted || widget.library.loadouts.any((l) => l.id == set.id)) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('세트는 저장하지 않았습니다. 레시피: ${slotSaveSummary(saves)}')),
    );
  }

  /// No slots yet: without a camera the blank slots ([WaitingSlots]), while
  /// reading the model's dial, otherwise a prompt to read. On short screens
  /// it all scrolls.
  Widget _empty() {
    final model = _session.model;
    // No camera: the tab's own shape with blank slots (WaitScreen plan B).
    if (model == null) {
      return WaitingSlots(
        onBluetooth: switch (widget.bluetooth) {
          null => null,
          final link => () => unawaited(_readBluetooth(link)),
        },
        bluetoothNote: _lastBle,
      );
    }
    final Widget? dial = _session.busy ? DialSpinLoader(model: model) : null;
    final Widget? below = switch (model) {
      _ when _session.busy => null,
      // Connected but not read: one thing to do, centred (R3); the rare
      // restore stays a quiet text button beside it.
      _ => EmptyState(
        '사용자 설정을 아직 불러오지 않았습니다',
        icon: AppIcons.camera,
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            FilledButton.icon(
              onPressed: _idle ? _readAll : null,
              icon: const MotionIcon(AppIcons.arrowsClockwise),
              label: const Text('사용자 설정 불러오기'),
            ),
            TextButton(
              onPressed: _idle ? _restore : null,
              child: const Text('백업에서 복원'),
            ),
          ],
        ),
      ),
    };
    // One scroll for the dial and the guide: split in two, the guide got
    // only half the height on a phone and its last card was cut off.
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xl,
          children: [?dial, ?below],
        ),
      ),
    );
  }

  static const _title = '카메라';

  String get _subtitle => [?_session.model, '사용자 설정 C1–C7'].join(' · ');

  /// Wide (Figma 23:2): under the screen title, one frame with C1–C7 at
  /// the left and the picked slot at the right. From [SlotsPage.cardsWidth]
  /// the slots are cards, with the "C1–C7 전체" block under them (A3).
  Widget _wide({required bool cards}) {
    return TitledScreen(
      title: _title,
      subtitle: _subtitle,
      trailing: _headActions(),
      child: FramedSplit(
        sideWidth: cards
            ? SlotsPage.cardsSideWidth
            : FramedSplit.defaultSideWidth,
        side: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: SlotColumn(
                  reveal: true,
                  cards: cards,
                  selected: _selected,
                  onSelect: (slot) => setState(() => _selected = slot),
                  pending: {
                    for (final s in _slots)
                      if (_hasChanges(s)) s.slot,
                  },
                  writing: _writing,
                  done: _done,
                  slots: [for (final s in _slots) _slotCell(s, cards: cards)],
                ),
              ),
            ),
            if (cards) _whole(),
          ],
        ),
        main: _pane(),
      ),
    );
  }

  SlotCell _slotCell(SlotSnapshot snapshot, {required bool cards}) {
    final name = _names[snapshot.slot] ?? snapshot.name;
    final values = _valuesOf(snapshot);
    return (
      filled: true,
      child: KeyedSubtree(
        key: SlotsPage.slotKey(snapshot.slot),
        child: Column(
          mainAxisAlignment: cards
              ? MainAxisAlignment.start
              : MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name.isEmpty ? '이름 없는 설정' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(
              filmOf(values),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            if (cards) ...[
              const SizedBox(height: AppSpacing.xs),
              // One line of values; what does not fit is cut, not wrapped.
              Expanded(
                child: ClipRect(
                  child: Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    clipBehavior: Clip.hardEdge,
                    children: [
                      for (final (label, value) in slotHighlights(values))
                        ValueChip(label: label, value: value),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Under the slot cards (A3): the set that matches C1–C7 as they are, and
  /// the two ways to keep all seven. Both stay in the "more" menu too.
  Widget _whole() {
    return ListenableBuilder(
      listenable: widget.library,
      builder: (context, _) {
        final same = [
          for (final set in widget.library.loadouts)
            if (loadoutOnCamera(
              widget.library.slotRecipes(set),
              _slots,
              names: true,
            ))
              set.name,
        ].firstOrNull;
        return Container(
          key: SlotsPage.wholeKey,
          // Clear of the shutter strip, which runs the full width.
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md + ShutterBar.insetOf(context),
          ),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.sm,
            children: [
              Row(
                spacing: AppSpacing.sm,
                children: [
                  const Text('C1–C7 전체', style: AppType.label),
                  const Spacer(),
                  Text(
                    same == null ? '같은 세트 없음' : '같은 세트',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (same != null)
                    Flexible(
                      child: Text(
                        same,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                ],
              ),
              Row(
                spacing: AppSpacing.sm,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: SlotsPage.wholeSaveAsSetKey,
                      onPressed: _idle ? _saveAsSet : null,
                      child: const Text('세트로 저장'),
                    ),
                  ),
                  Expanded(
                    child: OutlinedButton(
                      key: SlotsPage.wholeKeepAllKey,
                      onPressed: _idle ? _keepAll : null,
                      child: const Text('레시피로 모두 저장'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// 좁은 화면(Figma 98:55366, 98:55530): C1–C7 목록과 고른 슬롯 요약, 단추. 요약의
  /// "설정 편집" 으로 그 슬롯의 편집을 열고, 위의 단추나 뒤로 가기로 목록에 돌아온다.
  Widget _compact() {
    if (_editing) {
      return PopScope(
        // Only while this tab is the one shown; a hidden tab stays alive.
        canPop: !TickerMode.valuesOf(context).enabled,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _editing = false);
        },
        child: _pane(
          back: BackTile(
            label: '사용자 설정 목록으로',
            onPressed: () => setState(() => _editing = false),
          ),
        ),
      );
    }
    // The head stands above the list, like the other tabs, so it stays
    // still while the tab turns.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TabHead(
          title: const Text(_title, style: AppType.screenTitle),
          subtitle: _subtitle,
          trailing: _headActions(),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            children: [
              // Read: the cards arrive as one wave in the same places the
              // blank waiting cards stood.
              for (final snapshot in _slots) ...[
                Reveal(
                  index: snapshot.slot - 1,
                  blur: true,
                  child: _card(snapshot),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// A phone slot card (camera-screen plan B): the C number, name and film,
  /// a few values to tell slots apart, and a dot while something waits to
  /// be saved. The picked card has an accent border.
  Widget _card(SlotSnapshot snapshot) {
    final on = snapshot.slot == _selected;
    final name = _names[snapshot.slot] ?? snapshot.name;
    final values = _valuesOf(snapshot);
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: SlotsPage.slotKey(snapshot.slot),
          borderRadius: BorderRadius.circular(AppRadius.md),
          // One tap picks the slot and opens its editor.
          onTap: () => setState(() {
            _selected = snapshot.slot;
            _editing = true;
          }),
          child: AnimatedContainer(
            duration: AppMotion.of(context, AppMotion.fade),
            curve: AppMotion.ease,
            padding: const EdgeInsets.all(AppSpacing.md),
            decoration: BoxDecoration(
              color: on ? AppColors.surfaceRaised : AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: on ? AppColors.accent : AppColors.line),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.md,
              children: [
                SizedBox(
                  width: MediaQuery.textScalerOf(context)
                      .scale(_cardNumberWidth),
                  child: Text(
                    'C${snapshot.slot}',
                    style: TextStyle(
                      fontFamily: AppType.dialFamily,
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: on ? AppColors.accent : AppColors.textMuted,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.xs,
                    children: [
                      RecipeNameFilm(
                        name: name.isEmpty ? '이름 없는 설정' : name,
                        film: filmOf(values),
                      ),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final (label, value) in slotHighlights(values))
                            ValueChip(label: label, value: value),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_hasChanges(snapshot)) const _PendingDot(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Room for "C7" in the card's dial type.
  static const _cardNumberWidth = 34.0;

  /// The picked slot: its head ([back] beside the number on phones) and the
  /// FILM, WHITE BALANCE and TONE plates.
  Widget _pane({Widget? back}) {
    final snapshot = _snapshot(_selected) ?? _slots.first;
    final slot = snapshot.slot;
    final changed = _hasChanges(snapshot);
    final save = _idle && changed ? () => _writeSlot(slot) : null;
    return SaveOfferer(
      offer: !changed
          ? null
          : SaveOffer(
              label: 'C$slot에 저장',
              onSave: save,
              busy: _session.busy,
              saved: 'C$slot · ${_names[slot] ?? snapshot.name}',
            ),
      child: _paneList(snapshot, back, save),
    );
  }

  Widget _paneList(SlotSnapshot snapshot, Widget? back, VoidCallback? save) {
    final camera = _cameraOf(snapshot);
    final values = _valuesOf(snapshot);
    final slot = snapshot.slot;
    final renamed = _names[slot];
    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md + ShutterBar.insetOf(context),
      ),
      children: [
        SlotHeader(
          back: back,
          slot: slot,
          name: renamed ?? snapshot.name,
          film: filmOf(values),
          onCamera: renamed == null ? null : snapshot.name,
          recipes: widget.library.recipes,
          menuKey: SlotsPage.recipeMenuKey,
          onLoad: (recipe) => _load(snapshot, recipe),
          onSave: save,
          // Saves the slot as it is on the camera, so it rests while other
          // values or a loaded recipe wait to be written.
          onKeep: _hasChanges(snapshot) ? null : () => _keepSlot(snapshot),
          keepKey: SlotsPage.keepSlotKey,
        ),
        const SizedBox(height: AppSpacing.sm),
        SettingsPlates(
          values: values,
          camera: camera,
          picked: _picked,
          rowKey: SlotsPage.rowKey,
          unknown: unknownCodes(snapshot),
          onPick: (plate, id) => setState(() => _picked[plate] = id),
          onChanged: (field, value) => _setValue(snapshot, field, value),
          onReread: _idle ? _readAll : null,
        ),
      ],
    );
  }
}

/// 아직 카메라에 쓰지 않은 값이 있는 슬롯의 실버 점.
class _PendingDot extends StatelessWidget {
  const _PendingDot();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '저장하지 않은 변경',
      child: Container(
        width: 8,
        height: 8,
        margin: const EdgeInsets.only(left: AppSpacing.sm),
        decoration: const BoxDecoration(
          color: AppColors.plate,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
