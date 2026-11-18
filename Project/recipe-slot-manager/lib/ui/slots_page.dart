import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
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
import 'package:recipe_slot_manager/ui/restore_dialog.dart';
import 'package:recipe_slot_manager/ui/settings_plates.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// 사용자 설정(C1–C7): 슬롯을 골라 값을 묶음별로 보고, 값을 바꾸거나 저장한 레시피로 바꿔
/// 카메라에 쓴다. 백업에서 복원도 여기서 한다.
class SlotsPage extends StatefulWidget {
  const SlotsPage({
    super.key,
    required this.session,
    required this.library,
    this.placeLogger,
  });

  /// Records where a set was saved from the set row.
  final PlaceLogger? placeLogger;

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

  /// 왼쪽 슬롯 줄을 두는 폭. 좁으면 위쪽 탭으로 바꾼다.
  static const _columnWidth = 840.0;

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

  /// 슬롯 번호 → 카메라 값. 지금 의미 없는 필드도 둔다(설정을 바꿔 볼 때 보이도록).
  var _camera = <int, Map<String, double>>{};

  /// 화면의 슬롯을 읽은 카메라 기종. 다른 카메라면 쓰지 않은 변경을 버린다.
  String? _readModel;

  CameraSession get _session => widget.session;

  /// 쓰기 도중 실패하면 카메라 값이 화면과 달라졌을 수 있으므로,
  /// 실패했을 때 [clearSlotsIf] 가 참이면 슬롯을 비워 다시 읽게 한다.
  /// 실패하면 그 이유를, 성공하면 null 을 돌려준다.
  Future<String?> _run(
    String label,
    Future<void> Function() action, {
    bool Function()? clearSlotsIf,
  }) async {
    final failure = await _session.run(label, action);
    if (mounted && failure != null && (clearSlotsIf?.call() ?? false)) {
      setState(() => _slots = const []);
    }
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
              _session.log.add('C${now.slot} 이 카메라에서 바뀌어 고친 값을 지웠습니다');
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
        reason: '다른 카메라가 연결되었습니다. C1–C7을 다시 읽으세요',
      );
      return;
    }
    // 쓰는 동안 바꾼 값은 남도록, 지금 값만 쓰고 쓴 것만 지운다.
    final written = Map<String, double>.of(_pending[slot] ?? const {});
    final rename = _names[slot];
    var name = rename ?? _snapshot(slot)?.name;
    var started = false;
    String? problem;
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
      final result = await _session.camera.writeSlot(target, current: current);
      _forgetWritten(slot, written, rename, result);
      _session.logWriteWarnings([result]);
      problem = _session.checkWrite([result], await _reload());
    }, clearSlotsIf: () => started);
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
        reason: reason,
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
      _session.log.add('복원 실패: 백업 목록 ${e.message}');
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
          '백업 모델(${backup.model})이 연결된 카메라(${_session.model})와 다릅니다',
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
      showSaveFailure(context, big: 'C1–C7', name: name, reason: reason);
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

  /// 칩을 누르면 그 값 줄을 고른다.
  void _goTo(SlotChange change) {
    final id = change.field?.id;
    if (id == null) return;
    for (final (title, ids) in slotSections) {
      if (ids.contains(id)) setState(() => _picked[title] = id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_session, widget.library]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          if (_slots.isEmpty) return _empty();
          final wide = constraints.maxWidth >= SlotsPage._columnWidth;
          final slots = wide ? _wide() : _compact();
          final sets = widget.library.loadouts;
          // The editor of one slot (phones) is no place to swap all seven.
          if (sets.isEmpty || (_editing && !wide)) return slots;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _setRow(sets),
              Expanded(child: slots),
            ],
          );
        },
      ),
    );
  }

  bool get _idle => _session.connected && !_session.busy;

  /// The sets, each one tap from being written to C1–C7. A set already on
  /// the camera is ticked and cannot be pressed.
  Widget _setRow(List<Loadout> sets) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      0,
    ),
    child: Row(
      spacing: AppSpacing.sm,
      children: [
        Text('세트', style: AppType.label),
        for (final set in sets)
          _setButton(set, widget.library.slotRecipes(set)),
      ],
    ),
  );

  Widget _setButton(Loadout set, List<Recipe?> recipes) {
    final onCamera = loadoutOnCamera(recipes, _slots);
    final empty = recipes.every((r) => r == null);
    return Semantics(
      label: onCamera ? '${set.name}, 카메라에 있음' : '${set.name} 세트를 C1–C7에 저장',
      button: true,
      child: ExcludeSemantics(
        child: OutlinedButton.icon(
          key: SlotsPage.loadoutKey(set.id),
          onPressed: onCamera || empty || !_idle
              ? null
              : () => saveLoadout(
                  context,
                  session: _session,
                  library: widget.library,
                  loadout: set,
                  placeLogger: widget.placeLogger,
                ),
          icon: MotionIcon(
            onCamera ? AppIcons.check : AppIcons.stack,
            size: 18,
          ),
          label: Text(set.name),
        ),
      ),
    );
  }

  List<Widget> _actions({required bool loaded}) => [
    OutlinedButton(
      onPressed: _idle ? _readAll : null,
      child: Text(loaded ? '다시 읽기' : 'C1–C7 읽기'),
    ),
    OutlinedButton(
      onPressed: _idle ? _restore : null,
      child: const Text('백업에서 복원'),
    ),
  ];

  /// 단추 둘을 같은 폭으로 나란히 둔다.
  Widget _actionRow() => Row(
    children: [
      for (final (i, action) in _actions(loaded: true).indexed) ...[
        if (i > 0) const SizedBox(width: AppSpacing.sm),
        Expanded(child: action),
      ],
    ],
  );

  /// No slots yet: without a camera the waiting dial and how to connect
  /// (Figma 55:2), while reading the model's dial, otherwise a prompt to
  /// read. On short screens it all scrolls.
  Widget _empty() {
    final model = _session.model;
    final Widget? dial = switch (model) {
      null => const DialSpinLoader.waiting(),
      _ when _session.busy => DialSpinLoader(model: model),
      _ => null,
    };
    final Widget? below = switch (model) {
      null => const _NoCameraGuide(),
      _ when _session.busy => null,
      _ => Column(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.lg,
        children: [
          const Text('C1–C7을 읽으세요', textAlign: TextAlign.center),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: _actions(loaded: false),
          ),
        ],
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

  String get _title => ['사용자 설정', ?_session.model].join(' ');

  /// 넓은 화면(Figma 23:2): 화면 제목 아래 한 틀 안에 왼쪽 C1–C7 줄과 단추, 오른쪽 고른 슬롯.
  Widget _wide() {
    return TitledScreen(
      title: _title,
      child: FramedSplit(
        side: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: SlotColumn(
                    selected: _selected,
                    onSelect: (slot) => setState(() => _selected = slot),
                    slots: [for (final s in _slots) _slotCell(s)],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _actionRow(),
            ],
          ),
        ),
        main: _pane(),
      ),
    );
  }

  SlotCell _slotCell(SlotSnapshot snapshot) {
    final name = _names[snapshot.slot] ?? snapshot.name;
    return (
      filled: true,
      child: KeyedSubtree(
        key: SlotsPage.slotKey(snapshot.slot),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name.isEmpty ? '이름 없는 설정' : name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    filmOf(_valuesOf(snapshot)),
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
            if (_hasChanges(snapshot)) const _PendingDot(),
          ],
        ),
      ),
    );
  }

  /// 좁은 화면(Figma 98:55366, 98:55530): C1–C7 목록과 고른 슬롯 요약, 단추. 요약의
  /// "설정 편집" 으로 그 슬롯의 편집을 열고, 위의 단추나 뒤로 가기로 목록에 돌아온다.
  Widget _compact() {
    if (_editing) {
      final slot = (_snapshot(_selected) ?? _slots.first).slot;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) setState(() => _editing = false);
        },
        child: _pane(
          lead: [
            TitleRow(
              title: 'C$slot 설정 편집',
              back: BackTile(
                label: '사용자 설정 목록으로',
                onPressed: () => setState(() => _editing = false),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        Text(_title, style: AppType.screenTitle),
        const SizedBox(height: AppSpacing.md),
        const Text('C1–C7', style: AppType.label),
        const SizedBox(height: AppSpacing.sm),
        for (final snapshot in _slots) _row(snapshot),
        const SizedBox(height: AppSpacing.lg),
        _summary(),
        const SizedBox(height: AppSpacing.md),
        _actionRow(),
      ],
    );
  }

  /// 휴대폰 목록의 슬롯 한 줄: C 번호, 이름과 필름, 쓰지 않은 변경 점. 고른 줄은 빨간 막대.
  Widget _row(SlotSnapshot snapshot) {
    final on = snapshot.slot == _selected;
    final name = _names[snapshot.slot] ?? snapshot.name;
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        key: SlotsPage.slotKey(snapshot.slot),
        // One tap picks the slot and opens its editor; the summary card
        // below stays for coming back to the same slot.
        onTap: () => setState(() {
          _selected = snapshot.slot;
          _editing = true;
        }),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fade),
          curve: AppMotion.ease,
          constraints: BoxConstraints(
            minHeight: AppBreakpoints.tapHeight(context, 64),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: on ? AppColors.surfaceRaised : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border(
              left: BorderSide(
                color: on ? AppColors.accent : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          child: Row(
            spacing: AppSpacing.lg,
            children: [
              Text(
                'C${snapshot.slot}',
                style: TextStyle(
                  fontFamily: AppType.dialFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: on ? AppColors.accent : AppColors.textMuted,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? '이름 없는 설정' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      filmOf(_valuesOf(snapshot)),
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
              if (_hasChanges(snapshot)) const _PendingDot(),
            ],
          ),
        ),
      ),
    );
  }

  /// 고른 슬롯 요약 카드: 번호와 이름, 바뀐 값 하나, 설정 편집 단추.
  Widget _summary() {
    final snapshot = _snapshot(_selected) ?? _slots.first;
    final slot = snapshot.slot;
    final name = _names[slot] ?? snapshot.name;
    final changes = _changesOf(snapshot);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppDecor.panel,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Text(
            'C$slot · ${name.isEmpty ? '이름 없는 설정' : name}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          if (changes.isNotEmpty)
            Text(
              [
                changeText(changes.first),
                if (changes.length > 1) '+${changes.length - 1}',
              ].join('  '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          FilledButton(
            onPressed: () => setState(() => _editing = true),
            child: Text('C$slot 설정 편집 →'),
          ),
        ],
      ),
    );
  }

  /// 이름을 바꿨으면 그것부터, 이어 카메라 값과 달라진 값.
  List<SlotChange> _changesOf(SlotSnapshot snapshot) => [
    if (_names[snapshot.slot] case final renamed?)
      (field: null, before: snapshot.name, after: renamed),
    ...fieldChanges(_cameraOf(snapshot), _valuesOf(snapshot)),
  ];

  /// 고른 슬롯: [lead] 아래 머리와 FILM·WHITE BALANCE·TONE 묶음.
  Widget _pane({List<Widget> lead = const []}) {
    final snapshot = _snapshot(_selected) ?? _slots.first;
    final slot = snapshot.slot;
    final changes = _changesOf(snapshot);
    final save = _idle && changes.isNotEmpty ? () => _writeSlot(slot) : null;
    return SaveOfferer(
      offer: changes.isEmpty
          ? null
          : SaveOffer(
              label: 'C$slot에 저장',
              onSave: save,
              busy: _session.busy,
              saved: 'C$slot · ${_names[slot] ?? snapshot.name}',
            ),
      child: _paneList(snapshot, lead, changes, save),
    );
  }

  Widget _paneList(
    SlotSnapshot snapshot,
    List<Widget> lead,
    List<SlotChange> changes,
    VoidCallback? save,
  ) {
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
        ...lead,
        SlotHeader(
          slot: slot,
          name: renamed ?? snapshot.name,
          film: filmOf(values),
          loaded: renamed != null,
          recipes: widget.library.recipes,
          changes: changes,
          menuKey: SlotsPage.recipeMenuKey,
          onLoad: (recipe) => _load(snapshot, recipe),
          onChangeTap: _goTo,
          onSave: save,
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

/// How to get the camera talking (Figma 55:2): a note and two checks.
class _NoCameraGuide extends StatelessWidget {
  const _NoCameraGuide();

  static const _maxWidth = 440.0;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: _maxWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: AppDecor.panel,
            child: const Column(
              spacing: AppSpacing.sm,
              children: [
                Text(
                  '카메라 연결 대기',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                Text(
                  'USB 케이블과 카메라 전원을 확인하세요',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          const Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: [
              _Check(
                icon: AppIcons.plugs,
                title: 'USB 케이블 연결',
                body: '카메라를 USB로 연결하세요',
              ),
              _Check(
                icon: AppIcons.power,
                title: '카메라 전원 확인',
                body: '카메라 전원을 켜세요',
              ),
              _Check(
                icon: AppIcons.camera,
                title: 'PC 연결 모드',
                body: 'USB RAW 변환/백업 복원으로 두세요',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  static const _width = 216.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _width,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: AppDecor.panel,
      child: Column(
        spacing: AppSpacing.xs,
        children: [
          Container(
            padding: const EdgeInsets.all(AppSpacing.xs),
            decoration: const BoxDecoration(
              color: AppColors.plate,
              borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
            ),
            child: Icon(icon, size: 18, color: AppColors.plateText),
          ),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
