import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/slot_column.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/recipe/recipe_diff.dart';
import 'package:recipe_slot_manager/ui/app_shell.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// 세트를 카메라의 현재 7슬롯과 비교해 바뀌는 값을 보이고, 한 번에 쓴다. 다 쓰면 [placeLogger] 가
/// 위치와 세트를 기록한다. 왼쪽 C1–C7 줄은 슬롯마다 같음·바뀜 수를, 오른쪽은 고른 슬롯의 바뀌는
/// 값을 NAME·FILM·WHITE BALANCE·TONE 묶음으로 보인다. 시안: `ApplyScreen`.
class ApplyLoadoutPage extends StatefulWidget {
  const ApplyLoadoutPage({
    super.key,
    required this.session,
    required this.library,
    required this.loadout,
    this.placeLogger,
  });

  final CameraSession session;
  final LibraryStore library;
  final Loadout loadout;
  final PlaceLogger? placeLogger;

  /// PRD 성공 기준: 7슬롯 전체 쓰기 10초 이내.
  static const targetDuration = Duration(seconds: 20);

  static Key slotKey(int slot) => ValueKey('apply-slot-$slot');

  @override
  State<ApplyLoadoutPage> createState() => _ApplyLoadoutPageState();
}

class _ApplyLoadoutPageState extends State<ApplyLoadoutPage> {
  List<SlotSnapshot>? _current;
  Duration? _elapsed;

  /// 고른 슬롯(1부터). null 이면 레시피가 든 첫 슬롯.
  int? _selected;

  CameraSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _current = _session.lastSlots;
    if (_session.connected && _current == null) _read();
  }

  /// Connecting reads C1–C7 itself.
  Future<void> _connectAndRead() async {
    // What was read before the link dropped may no longer be true.
    setState(() => _current = null);
    await _session.connect();
    if (!mounted) return;
    setState(() => _current = _session.lastSlots);
  }

  Future<void> _read() => _session.run('불러오기', () async {
    final slots = await _session.readSlots();
    if (mounted) setState(() => _current = slots);
  });

  Future<void> _write() async {
    final logger = widget.placeLogger;
    // 위치 권한 창은 카메라에 쓰기 전에 띄운다. 거부해도 저장은 한다.
    await logger?.prepare();
    final recipes = widget.library.slotRecipes(widget.loadout);
    final failure = await _session.run('C1–C7에 저장', () async {
      final fresh = await _session.backupFromCamera(
        reason: '세트 "${widget.loadout.name}" 저장 전',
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
      final results = await _session.camera.writeSlots(targets, current: fresh);
      watch.stop();
      _session.logWriteWarnings(results);
      final after = await _session.readSlots();
      _session.logMismatches(results, after);
      if (mounted) {
        setState(() {
          _elapsed = watch.elapsed;
          _current = after;
        });
      }
    });
    if (failure == null) {
      // 레시피가 든 슬롯만 썼으므로 그 점만 켠다. 쓴 슬롯이 없으면 알릴 것도 없다.
      final written = [
        for (var i = 0; i < recipes.length; i++)
          if (recipes[i] != null) (slot: i + 1, name: recipes[i]!.name),
      ];
      if (mounted && written.isNotEmpty) {
        showSavePopup(
          context,
          big: written.length <= 3
              ? written.map((w) => 'C${w.slot}').join('  ')
              : 'C1–C7',
          slots: [for (final w in written) w.slot],
          names: [for (final w in written) w.name],
        );
      }
      // 기록은 위치를 받을 때까지 걸릴 수 있어 기다리지 않는다.
      unawaited(
        logger?.record(
          loadout: widget.loadout,
          slots: [for (final recipe in recipes) recipe?.name],
          model: _session.model,
        ),
      );
    } else if (mounted) {
      // 쓰기가 중간에 멈추면 비교 화면이 카메라와 다를 수 있으므로 비우고 다시 읽게 한다.
      setState(() => _current = null);
      showSaveFailure(
        context,
        big: 'C1–C7',
        name: widget.loadout.name,
        reason: failure,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            CameraBar(session: _session),
            const Divider(height: 1),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_session, widget.library]),
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _header(),
                    Expanded(child: _body()),
                  ],
                ),
              ),
            ),
            LogPanel(log: _session.log),
          ],
        ),
      ),
    );
  }

  /// Title and set name, time taken, save (Figma 25:2).
  Widget _header() {
    final elapsed = _elapsed;
    final slow = elapsed != null && elapsed > ApplyLoadoutPage.targetDuration;
    final name = [
      Expanded(
        child: Text(
          widget.loadout.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textMuted,
          ),
        ),
      ),
    ];
    final save = [
      if (elapsed != null)
        Text(
          '${(elapsed.inMilliseconds / 1000).toStringAsFixed(1)}초',
          style: AppType.numeric.copyWith(
            color: slow ? AppColors.danger : AppColors.success,
            fontWeight: FontWeight.w600,
          ),
        ),
      FilledButton(
        onPressed: _current == null || _session.busy ? null : _write,
        style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
        child: const Text('C1–C7 전체에 저장'),
      ),
    ];
    // Figma 25:2 keeps it on one row; phones put the save button under it.
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: ScreenHeader('세트 비교·저장', trailing: [...name, ...save]),
    );
  }

  Widget _body() {
    final current = _current;
    final model = _session.model;
    if (model == null) {
      return Center(
        child: FilledButton(
          onPressed: _session.busy ? null : _connectAndRead,
          child: const Text('카메라 연결 후 불러오기'),
        ),
      );
    }
    if (current == null) {
      return Center(
        child: _session.busy
            ? Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: DialSpinLoader(model: model),
                ),
              )
            : OutlinedButton(onPressed: _read, child: const Text('다시 불러오기')),
      );
    }
    return _comparison(current);
  }

  /// 왼쪽 C1–C7 줄과 오른쪽 고른 슬롯. 좁으면 위아래로.
  Widget _comparison(List<SlotSnapshot> current) {
    final recipes = widget.library.slotRecipes(widget.loadout);
    final diffs = [
      for (final (i, slot) in current.indexed)
        SlotDiff.of(slot, i < recipes.length ? recipes[i] : null),
    ];
    final selected =
        _selected ??
        (diffs.indexWhere((d) => d.recipe != null) + 1).clamp(1, diffs.length);
    final column = SlotColumn(
      selected: selected,
      onSelect: (slot) => setState(() => _selected = slot),
      slots: [
        for (final diff in diffs)
          (
            filled: diff.recipe != null,
            child: KeyedSubtree(
              key: ApplyLoadoutPage.slotKey(diff.current.slot),
              child: _SlotLine(diff: diff),
            ),
          ),
      ],
    );
    return SlotSplit(
      slots: column,
      detail: _SlotDetail(diff: diffs[selected - 1]),
    );
  }
}

/// 슬롯 하나의 카메라 값과 넣을 레시피, 그 사이에 바뀌는 것. 화면과 떨어진 순수 계산.
final class SlotDiff {
  const SlotDiff._(this.current, this.recipe, this.renamed, this.changes);

  factory SlotDiff.of(SlotSnapshot current, Recipe? recipe) => SlotDiff._(
    current,
    recipe,
    recipe != null && recipe.name != current.name,
    recipe == null ? const [] : diffValues(decodeSlot(current), recipe.values),
  );

  final SlotSnapshot current;

  /// null 이면 이 세트가 비워 둔 슬롯(카메라 그대로).
  final Recipe? recipe;
  final bool renamed;
  final List<FieldChange> changes;

  /// 바뀌는 것의 수. 이름도 하나로 센다.
  int get count => (renamed ? 1 : 0) + changes.length;

  /// 바뀌는 값을 묶음(NAME, 그리고 [slotSections] 순서)으로 나눈다. 빈 묶음은 뺀다.
  List<(String title, List<(String label, String before, String after)>)>
  get groups => [
    if (recipe case final recipe? when renamed)
      ('NAME', [('NAME', current.name, recipe.name)]),
    for (final (title, ids) in slotSections)
      if ([
            for (final c in changes)
              if (ids.contains(c.field.id))
                (c.field.englishLabel.toUpperCase(), c.before, c.after),
          ]
          case final lines when lines.isNotEmpty)
        (title, lines),
  ];
}

/// 왼쪽 슬롯 줄의 칸: 레시피 이름(없으면 비움과 카메라 필름), 같음·바뀜 배지.
class _SlotLine extends StatelessWidget {
  const _SlotLine({required this.diff});

  final SlotDiff diff;

  @override
  Widget build(BuildContext context) {
    final recipe = diff.recipe;
    return Row(
      spacing: AppSpacing.sm,
      children: [
        Expanded(
          child: RecipeNameFilm(
            name: recipe?.name,
            film: filmOf(recipe?.values ?? decodeSlot(diff.current)),
          ),
        ),
        if (recipe != null) _CompareBadge(count: diff.count),
      ],
    );
  }
}

/// 같음(흐린 테두리) 또는 바뀜 수(실버).
class _CompareBadge extends StatelessWidget {
  const _CompareBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final same = count == 0;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: same ? null : AppColors.plate,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: same ? Border.all(color: AppColors.line) : null,
      ),
      child: Text(
        same ? '같음' : '바뀜 $count',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: same ? AppColors.textMuted : AppColors.plateText,
        ),
      ),
    );
  }
}

/// 고른 슬롯: 번호와 레시피 이름, 바뀌는 값 묶음(넓으면 두 줄).
class _SlotDetail extends StatelessWidget {
  const _SlotDetail({required this.diff});

  final SlotDiff diff;

  /// 묶음 두 개를 나란히 두는 폭.
  static const _twoColumns = 640.0;

  @override
  Widget build(BuildContext context) {
    final recipe = diff.recipe;
    final groups = diff.groups;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        Row(
          spacing: AppSpacing.md,
          children: [
            SlotNumber(diff.current.slot),
            Expanded(
              child: Text(
                recipe?.name ?? '비움',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: recipe == null ? AppColors.textDim : AppColors.text,
                ),
              ),
            ),
          ],
        ),
        if (groups.isNotEmpty)
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = AppSpacing.md;
              final two = constraints.maxWidth >= _twoColumns;
              final width = two
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final (title, lines) in groups)
                    SizedBox(
                      width: width,
                      child: _CompareGroup(title: title, lines: lines),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// 비교 묶음 하나: 머리 오른쪽에 카메라·저장 전과 저장 후, 줄마다 이전 값 → 이후 값(실버).
class _CompareGroup extends StatelessWidget {
  const _CompareGroup({required this.title, required this.lines});

  final String title;
  final List<(String label, String before, String after)> lines;

  static const _head = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: AppColors.plateMuted,
  );

  @override
  Widget build(BuildContext context) {
    return PlateCard(
      title: title,
      trailing: const Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.md,
        children: [
          Text('카메라 · 저장 전', style: _head),
          Text('저장 후', style: _head),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (label, before, after) in lines)
            _CompareLine(label: label, before: before, after: after),
        ],
      ),
    );
  }
}

class _CompareLine extends StatelessWidget {
  const _CompareLine({
    required this.label,
    required this.before,
    required this.after,
  });

  final String label;
  final String before;
  final String after;

  /// The after pill is at least this wide so short values line up.
  static const _afterMinWidth = 96.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.2,
                color: AppColors.textMuted,
              ),
            ),
          ),
          // Before → after hug the right edge (Figma 25:2) in the larger
          // share of the row; on phones both shrink instead of overflowing.
          Flexible(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: AppSpacing.sm,
              children: [
                Flexible(
                  child: Text(
                    before,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontFamily: AppType.dialFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const Icon(
                  AppIcons.arrowRight,
                  size: 14,
                  color: AppColors.textMuted,
                ),
                Flexible(
                  child: Container(
                    constraints: const BoxConstraints(minWidth: _afterMinWidth),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.plate,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    // Long names shrink rather than lose their end.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        after,
                        maxLines: 1,
                        style: const TextStyle(
                          fontFamily: AppType.dialFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.plateText,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
