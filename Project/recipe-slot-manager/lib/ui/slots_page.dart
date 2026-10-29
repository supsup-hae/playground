import 'dart:io';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/recipe/recipe_fields.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// 사용자 설정(C1–C7): 슬롯을 골라 값을 묶음별로 보고, 값을 바꾸거나 저장한 레시피로 바꿔
/// 카메라에 쓴다. 백업에서 복원도 여기서 한다.
class SlotsPage extends StatefulWidget {
  const SlotsPage({super.key, required this.session, required this.library});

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

  Future<void> _readAll() => _run('불러오기', _reload);

  Future<List<SlotSnapshot>> _reload() async {
    final slots = await _session.camera.readAllSlots();
    if (!mounted) return slots;
    setState(() {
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
    return slots;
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
    final failure = await _run('C$slot에 저장', () async {
      // 형식 오류는 백업을 남기기 전에 알린다.
      if (_snapshot(slot) case final shown?) {
        encodeValues(rename ?? '', written, base: shown);
      }
      final fresh = await _session.backupFromCamera();
      final current = fresh.firstWhere((s) => s.slot == slot);
      final target = encodeValues(rename ?? '', written, base: current);
      name = target.name;
      started = true;
      final results = [
        await _session.camera.writeSlot(target, current: current),
      ];
      _forgetWritten(slot, written, rename);
      _session.logWriteWarnings(results);
      _session.logMismatches(results, await _reload());
    }, clearSlotsIf: () => started);
    if (!mounted) return;
    if (failure == null) {
      showSavePopup(context, big: 'C$slot', slots: [slot], names: [?name]);
    } else {
      showSaveFailure(
        context,
        big: 'C$slot',
        slot: slot,
        name: name,
        reason: failure,
        onRetry: () => _retry(() => _writeSlot(slot)),
      );
    }
  }

  /// 쓴 값과 이름을 쓰지 않은 변경에서 지운다. 쓰는 동안 다시 바꾼 값은 남긴다.
  void _forgetWritten(int slot, Map<String, double> written, String? rename) {
    final pending = _pending[slot];
    if (pending != null) {
      for (final MapEntry(:key, :value) in written.entries) {
        if (pending[key] == value) pending.remove(key);
      }
    }
    if (rename != null && _names[slot] == rename) _names.remove(slot);
  }

  bool get _hasPending =>
      _names.isNotEmpty || _pending.values.any((p) => p.isNotEmpty);

  Future<void> _restore() async {
    if (_hasPending) {
      final discard = await showDialog<bool>(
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
    final file = await showDialog<File>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('복원할 백업'),
        children: [
          if (files.isEmpty)
            const Padding(padding: EdgeInsets.all(16), child: Text('백업이 없습니다')),
          for (final file in files)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, file),
              child: Text(file.uri.pathSegments.last),
            ),
        ],
      ),
    );
    if (file == null) return;
    var restored = false;
    final failure = await _run('복원', () async {
      final backup = await _session.backups.load(file);
      if (backup.model != _session.model) {
        _session.log.add(
          '복원 취소: 백업 모델(${backup.model})이 연결된 카메라(${_session.model})와 다릅니다',
        );
        return;
      }
      await _session.backupFromCamera();
      final results = await _session.camera.restore(backup.slots);
      restored = true;
      _pending.clear();
      _names.clear();
      _session.logWriteWarnings(results);
      _session.logMismatches(results, await _reload());
    }, clearSlotsIf: () => true);
    if (!mounted) return;
    final name = file.uri.pathSegments.last;
    if (failure == null && restored) {
      showSavePopup(
        context,
        big: 'C1–C7',
        names: [name],
        sweep: true,
        done: '복원',
      );
    } else if (failure != null) {
      showSaveFailure(context, big: 'C1–C7', name: name, reason: failure);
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
          return wide ? _wide() : _compact();
        },
      ),
    );
  }

  bool get _idle => _session.connected && !_session.busy;

  List<Widget> _actions({required bool loaded}) => [
    OutlinedButton(
      onPressed: _idle ? _readAll : null,
      child: Text(loaded ? '다시 읽기' : 'C1–C7 불러오기'),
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

  /// 슬롯이 비었을 때: 카메라가 없으면 대기 다이얼, 읽는 중이면 기종 다이얼 로딩, 아니면 안내.
  /// 낮은 칸에서는 다이얼만 줄이고, 안내 글은 글자 크기 설정대로 줄을 바꾼다.
  Widget _empty() {
    final model = _session.model;
    final (Widget? dial, String? hint) = switch (model) {
      null => (const DialSpinLoader.waiting(), '위에서 카메라를 연결한 뒤 C1–C7을 불러오세요'),
      _ when _session.busy => (DialSpinLoader(model: model), null),
      _ => (null, 'C1–C7을 불러오세요'),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dial != null)
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, child: dial),
              ),
            if (hint != null) ...[
              if (dial != null) const SizedBox(height: AppSpacing.xl),
              Text(hint, textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.lg),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                alignment: WrapAlignment.center,
                children: _actions(loaded: false),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 넓은 화면: 왼쪽 C1–C7 줄과 아래 단추, 오른쪽 고른 슬롯.
  Widget _wide() {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 300,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    child: SlotColumn(
                      selected: _selected,
                      onSelect: (slot) => setState(() => _selected = slot),
                      slots: [for (final s in _slots) _slotCell(s)],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _actionRow(),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.lg),
          Expanded(child: _pane()),
        ],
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

  /// 좁은 화면: 위에 단추와 C1–C7 탭, 아래 고른 슬롯.
  Widget _compact() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
            0,
          ),
          child: _actionRow(),
        ),
        const SizedBox(height: AppSpacing.sm),
        DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              for (final snapshot in _slots) Expanded(child: _tab(snapshot)),
            ],
          ),
        ),
        Expanded(child: _pane()),
      ],
    );
  }

  Widget _tab(SlotSnapshot snapshot) {
    final on = snapshot.slot == _selected;
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        key: SlotsPage.slotKey(snapshot.slot),
        onTap: () => setState(() => _selected = snapshot.slot),
        child: AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.fade),
          curve: AppMotion.ease,
          height: 44,
          decoration: BoxDecoration(
            color: on ? AppColors.surfaceRaised : Colors.transparent,
            border: Border(
              top: BorderSide(
                color: on ? AppColors.accent : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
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
              if (_hasChanges(snapshot))
                const Positioned(top: 4, right: 6, child: _PendingDot()),
            ],
          ),
        ),
      ),
    );
  }

  /// 고른 슬롯: 머리와 FILM·WHITE BALANCE·TONE 묶음.
  Widget _pane() {
    final snapshot = _snapshot(_selected) ?? _slots.first;
    final camera = _cameraOf(snapshot);
    final values = _valuesOf(snapshot);
    final slot = snapshot.slot;
    final renamed = _names[slot];
    final changes = <SlotChange>[
      if (renamed != null) (field: null, before: snapshot.name, after: renamed),
      ...fieldChanges(camera, values),
    ];
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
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
          onSave: _idle && changes.isNotEmpty ? () => _writeSlot(slot) : null,
        ),
        for (final (title, ids) in slotSections)
          if (_sectionFields(ids, values) case final fields
              when fields.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            SlotSection(
              title: title,
              fields: fields,
              values: values,
              camera: camera,
              picked: _pickedIn(title, fields),
              rowKey: SlotsPage.rowKey,
              onPick: (id) => setState(() => _picked[title] = id),
              onChanged: (field, value) => _setValue(snapshot, field, value),
            ),
          ],
      ],
    );
  }

  List<RecipeField> _sectionFields(
    List<String> ids,
    Map<String, double> values,
  ) => [
    for (final id in ids)
      if (fieldById[id] case final field? when isApplicable(field, values))
        field,
  ];

  String _pickedIn(String title, List<RecipeField> fields) {
    final picked = _picked[title];
    return fields.any((f) => f.id == picked) ? picked! : fields.first.id;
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
