import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/shutter.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/recipe/recipe_diff.dart';
import 'package:recipe_slot_manager/ui/app_shell.dart';
import 'package:recipe_slot_manager/ui/log_panel.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// Compares a set with the camera's C1–C7 and writes it in one go; then
/// [placeLogger] logs the place and the set. One plate shows which slots get
/// which recipe (ReviewRound2 R2-E); values are compared in the recipe
/// screen, not here.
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

  /// PRD success target: writing all seven slots within 20 seconds.
  static const targetDuration = Duration(seconds: 20);

  static Key slotKey(int slot) => ValueKey('apply-slot-$slot');

  @override
  State<ApplyLoadoutPage> createState() => _ApplyLoadoutPageState();
}

class _ApplyLoadoutPageState extends State<ApplyLoadoutPage> {
  List<SlotSnapshot>? _current;
  Duration? _elapsed;

  /// Off the phone layout the shutter sits right under the plate (N1),
  /// offered on this slot instead of the page's bottom strip. Not disposed,
  /// like [ShutterPage]'s: an offerer clears it a frame after it is gone.
  final _plateSlot = ShutterSlot();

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

  Future<void> _read() => _session.run('읽기', () async {
    final slots = await _session.readSlots();
    if (mounted) setState(() => _current = slots);
  });

  Future<void> _write() async {
    final saved = await saveLoadout(
      context,
      session: _session,
      library: widget.library,
      loadout: widget.loadout,
      placeLogger: widget.placeLogger,
    );
    if (!mounted) return;
    setState(() {
      // A write that stopped halfway may have left the camera unlike this
      // screen, so the compare is emptied to be read again.
      _current = saved?.after;
      if (saved != null) _elapsed = saved.elapsed;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ShutterPage(
      // The log sits under the shutter so the shutter never covers it.
      footer: LogPanel(log: _session.log),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            CameraBar(session: _session),
            const Divider(height: 1),
            Expanded(
              child: ListenableBuilder(
                listenable: Listenable.merge([_session, widget.library]),
                builder: (context, _) {
                  final offerer = SaveOfferer(
                    // Offered once C1–C7 are read to compare against.
                    offer: _current == null
                        ? null
                        : SaveOffer(
                            label: '카메라에 저장',
                            onSave: _session.busy ? null : _write,
                            busy: _session.busy,
                            saved: 'C1–C7',
                          ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _header(),
                        Expanded(child: _body()),
                      ],
                    ),
                  );
                  return _underPlate(context)
                      ? ShutterScope(slot: _plateSlot, child: offerer)
                      : offerer;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The shutter goes right under the plate instead of the page's bottom.
  bool _underPlate(BuildContext context) => !AppBreakpoints.isCompact(context);

  /// Title and set name, time taken, save (Figma 25:2).
  Widget _header() {
    final elapsed = _elapsed;
    final slow = elapsed != null && elapsed > ApplyLoadoutPage.targetDuration;
    final save = [
      if (elapsed != null)
        Text(
          '${(elapsed.inMilliseconds / 1000).toStringAsFixed(1)}초',
          style: AppType.numeric.copyWith(
            color: slow ? AppColors.danger : AppColors.success,
            fontWeight: FontWeight.w600,
          ),
        ),
    ];
    // Figma 25:2 keeps it on one row; phones put the save button under it.
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      // The set's name is the title; the shutter says what saving does.
      child: ScreenHeader(
        widget.loadout.name,
        backLabel: '세트 목록으로',
        trailing: save,
      ),
    );
  }

  Widget _body() {
    final current = _current;
    final model = _session.model;
    if (model == null) {
      return EmptyArea(
        child: EmptyState(
          '카메라 없음',
          icon: AppIcons.camera,
          action: FilledButton.icon(
            onPressed: _session.busy ? null : _connectAndRead,
            icon: const MotionIcon(AppIcons.plugs),
            label: const Text('카메라 연결 후 사용자 설정 불러오기'),
          ),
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
            : Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: ErrorLine(
                    '사용자 설정을 불러오지 못했습니다',
                    onRetry: _read,
                    retryLabel: '다시 불러오기',
                  ),
                ),
              ),
      );
    }
    return _comparison(current);
  }

  /// C1–C7 on one plate (R2-E): only the slots whose recipe changes are
  /// silver, "camera now → set"; values are not compared here.
  Widget _comparison(List<SlotSnapshot> current) {
    final recipes = widget.library.slotRecipes(widget.loadout);
    final diffs = [
      for (final (i, slot) in current.indexed)
        SlotDiff.of(slot, i < recipes.length ? recipes[i] : null),
    ];
    final changed = [
      for (final d in diffs)
        if (d.changing) 'C${d.current.slot}',
    ];
    final underPlate = _underPlate(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        // This context sits above ShutterPage's scope, so insetOf would give 0.
        AppSpacing.lg + (underPlate ? 0 : ShutterBar.height),
      ),
      // Wide windows keep "now → set" within one glance, centred with the
      // shutter right under it (N1).
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _plateMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _plate(diffs, changed),
              if (underPlate) ShutterBar(slot: _plateSlot),
            ],
          ),
        ),
      ),
    );
  }

  Widget _plate(List<SlotDiff> diffs, List<String> changed) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: AppDecor.panel,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, diff) in diffs.indexed)
          // The rows come in as one wave the first time (B2-2);
          // a read again keeps them and only their words change.
          KeyedSubtree(
            key: ApplyLoadoutPage.slotKey(diff.current.slot),
            child: Reveal(
              index: i,
              child: _ApplyLine(diff: diff, first: i == 0),
            ),
          ),
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: Text(
            changed.isEmpty
                ? '바뀌는 슬롯 없음'
                : '바뀌는 슬롯 ${changed.length}개 · ${changed.join(', ')}',
            style: const TextStyle(fontSize: 14, color: AppColors.text),
          ),
        ),
      ],
    ),
  );

  static const _plateMaxWidth = 720.0;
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

  /// The write changes this slot: a recipe goes in and its name or a value
  /// differs from the camera's.
  bool get changing => recipe != null && count > 0;
}

/// One slot on the plate: C number, what the camera has now, and what the
/// set puts there. A changing slot is silver with a red arrow; the rest are
/// low and dim.
class _ApplyLine extends StatelessWidget {
  const _ApplyLine({required this.diff, required this.first});

  final SlotDiff diff;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final recipe = diff.recipe;
    final changes = diff.changing;
    final now = diff.current.name.isEmpty
        ? filmOf(decodeSlot(diff.current))
        : diff.current.name;
    // Same name, other values: say how many values the write changes.
    final after = changes
        ? diff.renamed
              ? recipe!.name
              : '${recipe!.name} · 값 ${diff.changes.length}개 바뀜'
        : recipe != null
        ? '같음'
        : '카메라 그대로';
    final dim = changes ? AppColors.plateMuted : AppColors.textDim;
    return Container(
      constraints: BoxConstraints(minHeight: changes ? 44 : 36),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        gradient: changes ? AppDecor.plate : null,
        border: first
            ? null
            : const Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        spacing: AppSpacing.sm,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              'C${diff.current.slot}',
              style: TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: changes ? AppColors.plateText : AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              now,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 14, color: dim),
            ),
          ),
          if (changes)
            const Icon(AppIcons.arrowRight, size: 14, color: AppColors.accent)
          else
            SizedBox(
              width: 14,
              child: Text(
                '=',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: dim),
              ),
            ),
          Expanded(
            child: Text(
              after,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: changes ? FontWeight.w700 : FontWeight.w400,
                color: changes ? AppColors.plateText : dim,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
