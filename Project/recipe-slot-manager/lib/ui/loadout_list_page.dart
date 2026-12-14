import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/film_canister.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/ui/save_loadout.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/photo/place.dart';
import 'package:recipe_slot_manager/photo/place_log.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/photo/place_store.dart';
import 'package:recipe_slot_manager/ptp/ptp_codes.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/apply_loadout_page.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/loadout_aside.dart';
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';

enum _Sort { recent, name }

/// 상황별 세트 목록. 세트마다 필름 통(찬 슬롯 수, C1–C7 색 칸)을 놓고, 고른 세트의
/// 카드에서 C1–C7 레시피와 최근 저장한 곳·때를 보고 편집·비교·저장한다.
/// Wide: a shelf of canisters; the picked set's card unfolds under its shelf
/// row (D1). Phone: a row per set that unfolds into its card (M1). Both use
/// the same motion (P2). Boards: `FilmStudio`, `FilmPhone`, `FilmDetail`.
class LoadoutListPage extends StatefulWidget {
  const LoadoutListPage({
    super.key,
    required this.library,
    required this.session,
    this.placeLogger,
    this.places,
    this.photos,
  });

  final LibraryStore library;
  final CameraSession session;

  /// 세트를 카메라에 저장한 기록. 없으면 저장한 곳·때를 보이지 않는다.
  final PlaceLogger? placeLogger;

  /// 저장 기록 좌표의 장소 이름.
  final PlaceStore? places;

  /// Indexed photos, passed to the editor's PHOTOS plate.
  final PhotosSetup? photos;

  /// A canister on the shelf.
  static const canisterWidth = 104.0;

  static Key cardKey(String loadoutId) => ValueKey('loadout-card-$loadoutId');

  /// A set's canister on the shelf, or its row on a phone.
  static Key canisterKey(String loadoutId) =>
      ValueKey('loadout-canister-$loadoutId');

  @override
  State<LoadoutListPage> createState() => _LoadoutListPageState();
}

class _LoadoutListPageState extends State<LoadoutListPage> {
  var _sort = _Sort.recent;

  /// The set whose card shows; the first when none is picked yet.
  String? _picked;

  /// On a phone the picked row can be folded shut again.
  var _folded = false;

  /// The set whose card shows in the last build: the picked one, or the
  /// first when none is picked or the picked one is gone.
  String? _shown;

  Loadout _pickedOf(List<Loadout> loadouts) {
    final shown = loadouts.firstWhere(
      (l) => l.id == _picked,
      orElse: () => loadouts.first,
    );
    _shown = shown.id;
    return shown;
  }

  void _pick(String id, {required bool foldable}) => setState(() {
    // Compare with the set actually shown, so the first set (shown before
    // any pick) folds on its first tap.
    final again = id == _shown && !_folded;
    _folded = foldable && again;
    _picked = id;
  });

  void _push(Widget page) =>
      Navigator.of(context).push(AppPageRoute<void>(builder: (_) => page));

  void _create() => _push(
    LoadoutEditorPage(
      library: widget.library,
      loadout: Loadout(
        id: newRecipeId(),
        name: '새 세트',
        slots: List.filled(FujiProp.slotCount, null),
        updatedAt: DateTime.now().toUtc(),
      ),
      isNew: true,
      photos: widget.photos,
    ),
  );

  /// 세트마다 가장 최근의 저장 기록.
  Map<String, PlaceLog> _latestLogs() {
    final latest = <String, PlaceLog>{};
    for (final log in widget.placeLogger?.store.logs ?? const <PlaceLog>[]) {
      final seen = latest[log.loadoutId];
      if (seen == null || log.loggedAt.isAfter(seen.loggedAt)) {
        latest[log.loadoutId] = log;
      }
    }
    return latest;
  }

  List<Loadout> _sorted(List<Loadout> loadouts, Map<String, PlaceLog> latest) {
    final order = {for (var i = 0; i < loadouts.length; i++) loadouts[i].id: i};
    return [...loadouts]..sort(switch (_sort) {
      _Sort.name => (a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        return byName != 0 ? byName : order[a.id]!.compareTo(order[b.id]!);
      },
      // 저장한 적 없는 세트는 뒤로. 같은 무리 안에서는 원래 순서를 지킨다.
      _Sort.recent => (a, b) {
        final at = latest[a.id]?.loggedAt, bt = latest[b.id]?.loggedAt;
        if (at != null && bt != null && at != bt) return bt.compareTo(at);
        if ((at == null) != (bt == null)) return at == null ? 1 : -1;
        return order[a.id]!.compareTo(order[b.id]!);
      },
    });
  }

  /// `시부야구   10. 26  21:40`; the time alone when the place has no name.
  /// Null when it was never saved to the camera: nothing shows (N6).
  String? _lastText(PlaceLog? log) {
    if (log == null) return null;
    final at = log.loggedAt.add(log.utcOffset);
    final time = formatMonthDayTime(at);
    final place = switch (log.location) {
      final location? => widget.places?.place(placeKey(location)),
      null => null,
    };
    final name = [
      place?.locality,
      place?.admin,
    ].firstWhere((p) => p != null && p.isNotEmpty, orElse: () => null);
    return name == null ? time : '$name   $time';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        widget.library,
        widget.session,
        ?widget.placeLogger?.store,
        ?widget.places,
      ]),
      builder: (context, _) {
        final latest = _latestLogs();
        final loadouts = _sorted(widget.library.loadouts, latest);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(
              count: loadouts.length,
              sort: _sort,
              onSort: (sort) => setState(() => _sort = sort),
              onCreate: _create,
            ),
            Expanded(
              child: loadouts.isEmpty
                  // Scrolls, so a short landscape screen does not cut it.
                  ? EmptyArea(
                      child: EmptyState(
                        '세트 없음',
                        icon: AppIcons.stack,
                        action: FilledButton.icon(
                          onPressed: _create,
                          icon: const MotionIcon(AppIcons.plus),
                          label: const Text('새 세트'),
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) =>
                          constraints.maxWidth >= AppBreakpoints.split
                          ? _shelf(loadouts, latest)
                          : _rows(loadouts, latest),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _shelf(List<Loadout> loadouts, Map<String, PlaceLog> latest) {
    final picked = _pickedOf(loadouts);
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = AppSpacing.lg;
        const item = _ShelfCanister.width;
        final inner = constraints.maxWidth - 2 * AppSpacing.lg;
        final perRow = math.max(1, ((inner + gap) / (item + gap)).floor());
        final rows = [
          for (var i = 0; i < loadouts.length; i += perRow)
            loadouts.indexed.skip(i).take(perRow).toList(),
        ];
        return ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.md,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          children: [
            for (final row in rows) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: gap,
                children: [
                  for (final (index, loadout) in row)
                    Reveal(
                      key: ValueKey('reveal-${loadout.id}'),
                      index: index,
                      child: _ShelfCanister(
                        key: LoadoutListPage.canisterKey(loadout.id),
                        name: loadout.name,
                        colors: _colors(loadout),
                        picked: loadout.id == picked.id,
                        onCamera: _onCamera(loadout),
                        onTap: () => _pick(loadout.id, foldable: false),
                      ),
                    ),
                ],
              ),
              // D1: the picked set unfolds under its own shelf row.
              AnimatedSize(
                duration: AppMotion.of(context, AppMotion.open),
                curve: AppMotion.ease,
                alignment: Alignment.topCenter,
                child: switch (row.indexWhere((e) => e.$2.id == picked.id)) {
                  -1 => const SizedBox(width: double.infinity, height: gap),
                  final at => _Unfold(
                    pointAt: at * (item + gap) + item / 2,
                    child: _card(
                      picked,
                      latest,
                      stagger: true,
                      columns: 2,
                      // Wide windows: the set's photos under it and what it
                      // means for the camera beside it (A1-2).
                      wide:
                          MediaQuery.sizeOf(context).width >=
                          AppBreakpoints.wide,
                    ),
                  ),
                },
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _rows(List<Loadout> loadouts, Map<String, PlaceLog> latest) {
    final picked = _folded ? null : _pickedOf(loadouts);
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      children: [
        for (final (index, loadout) in loadouts.indexed)
          Reveal(
            key: ValueKey('reveal-${loadout.id}'),
            index: index,
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: FocusDim(
                fadeOnly: true,
                state: picked == null
                    ? FocusDimState.none
                    : loadout.id == picked.id
                    ? FocusDimState.none
                    : FocusDimState.dimmed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CanisterRow(
                      key: LoadoutListPage.canisterKey(loadout.id),
                      name: loadout.name,
                      colors: _colors(loadout),
                      picked: loadout.id == picked?.id,
                      onCamera: _onCamera(loadout),
                      onTap: () => _pick(loadout.id, foldable: true),
                    ),
                    // M1: the picked set unfolds under its row.
                    AnimatedSize(
                      duration: AppMotion.of(context, AppMotion.open),
                      curve: AppMotion.ease,
                      alignment: Alignment.topCenter,
                      child: loadout.id == picked?.id
                          ? Padding(
                              padding: const EdgeInsets.only(
                                top: AppSpacing.xs,
                              ),
                              child: _card(
                                loadout,
                                latest,
                                head: false,
                                stagger: true,
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Color?> _colors(Loadout loadout) => [
    for (final recipe in widget.library.slotRecipes(loadout)) filmColor(recipe),
  ];

  bool _onCamera(Loadout loadout) => loadoutOnCamera(
    widget.library.slotRecipes(loadout),
    widget.session.lastSlots,
  );

  Widget _card(
    Loadout loadout,
    Map<String, PlaceLog> latest, {
    bool head = true,
    bool stagger = false,
    int columns = 1,
    bool wide = false,
  }) {
    final recipes = widget.library.slotRecipes(loadout);
    final photos = widget.photos;
    // Editing or applying the set grows out of its card.
    return OpenFrom(
      child: _LoadoutCard(
        key: LoadoutListPage.cardKey(loadout.id),
        head: head,
        stagger: stagger,
        columns: columns,
        photos: wide && photos != null
            ? LoadoutPhotos(
                recipes: recipes,
                photos: photos,
                library: widget.library,
                session: widget.session,
              )
            : null,
        aside: wide
            ? LoadoutAside(
                recipes: recipes,
                camera: widget.session.lastSlots,
                logs: [
                  for (final log
                      in widget.placeLogger?.store.logs ?? const <PlaceLog>[])
                    if (log.loadoutId == loadout.id) log,
                ],
                photos: photos,
              )
            : null,
        name: loadout.name,
        recipes: recipes,
        onCamera: loadoutOnCamera(recipes, widget.session.lastSlots),
        last: _lastText(latest[loadout.id]),
        onEdit: () => _push(
          LoadoutEditorPage(
            library: widget.library,
            loadout: loadout,
            isNew: false,
            photos: widget.photos,
          ),
        ),
        onApply: () => _push(
          ApplyLoadoutPage(
            session: widget.session,
            library: widget.library,
            loadout: loadout,
            placeLogger: widget.placeLogger,
          ),
        ),
        // Nothing to write for an empty set, and one job at a time.
        onSave: recipes.every((r) => r == null) || widget.session.busy
            ? null
            : () async {
                final sure = await confirmLoadoutWrite(
                  context,
                  loadout: loadout,
                  recipes: recipes,
                );
                if (!sure || !mounted) return;
                await saveLoadout(
                  context,
                  session: widget.session,
                  library: widget.library,
                  loadout: loadout,
                  placeLogger: widget.placeLogger,
                );
              },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.count,
    required this.sort,
    required this.onSort,
    required this.onCreate,
  });

  final int count;
  final _Sort sort;
  final ValueChanged<_Sort> onSort;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final oneRow = BarInset.maybeOf(context) != null;
    final title = TabHead.band(
      context,
      Text.rich(
        TextSpan(
          text: '세트 ',
          children: [
            TextSpan(
              text: '$count',
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
      ),
    );
    final actions = Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _SortToggle(value: sort, onChanged: onSort, dense: oneRow),
        AppIconButton(
          look: IconButtonLook.outline,
          label: '새 세트',
          onPressed: onCreate,
          icon: const MotionIcon(AppIcons.plus),
        ),
      ],
    );
    // Laid out by hand so the actions wrap under the title on narrow
    // screens; the padding and the title band match TabHead. In the camera
    // bar's row (A1-1) they stay on the title's row.
    return StillChrome(
      child: Padding(
        padding: TabHead.padOf(context),
        child: oneRow
            ? Row(
                spacing: AppSpacing.md,
                children: [
                  Expanded(child: title),
                  actions,
                ],
              )
            : Wrap(
                crossAxisAlignment: WrapCrossAlignment.start,
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.sm,
                children: [title, actions],
              ),
      ),
    );
  }
}

/// 최근 저장·이름 정렬 세그먼트. 고른 쪽은 작은 칩 빨강.
class _SortToggle extends StatelessWidget {
  const _SortToggle({
    required this.value,
    required this.onChanged,
    this.dense = false,
  });

  final _Sort value;
  final ValueChanged<_Sort> onChanged;

  /// Low enough to sit in the camera bar's row (A1-1).
  final bool dense;

  /// With the panel's padding as tall as an icon button.
  static const _denseHeight = 32.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '정렬',
      container: true,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration: AppDecor.panel,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.xs,
          children: [
            for (final (sort, label) in const [
              (_Sort.recent, '최근 저장'),
              (_Sort.name, '이름'),
            ])
              Semantics(
                selected: sort == value,
                child: TextButton(
                  onPressed: () => onChanged(sort),
                  style: TextButton.styleFrom(
                    minimumSize: Size(
                      0,
                      dense
                          ? _denseHeight
                          : AppBreakpoints.tapHeight(
                              context,
                              AppControl.desktopHeight,
                            ),
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    backgroundColor: sort == value
                        ? AppColors.chip
                        : Colors.transparent,
                    foregroundColor: sort == value
                        ? AppColors.onChip
                        : AppColors.textMuted,
                    textStyle: DefaultTextStyle.of(context).style
                        .copyWith(fontSize: 12, fontWeight: FontWeight.w700),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                  ),
                  child: Text(label),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LoadoutCard extends StatelessWidget {
  const _LoadoutCard({
    super.key,
    required this.name,
    required this.recipes,
    required this.onCamera,
    required this.last,
    required this.onEdit,
    required this.onApply,
    required this.onSave,
    this.head = true,
    this.stagger = false,
    this.columns = 1,
    this.photos,
    this.aside,
  });

  /// Under the C1–C7 lines on wide windows: the set's photos (A1-2).
  final Widget? photos;

  /// At the right of the card on wide windows (A1-2), [LoadoutAside.width].
  final Widget? aside;

  /// The silver head with the name; off under a phone row that shows it.
  final bool head;

  /// Unfolded under its canister or row, the C1–C7 lines come in one after
  /// another (P2, D1).
  final bool stagger;

  /// C1–C7 in one column, or two (C1–C4 | C5–C7) on a wide window.
  final int columns;
  final String name;
  final List<Recipe?> recipes;

  /// 지금 카메라 C1–C7 이 이 세트와 같은지.
  final bool onCamera;

  /// Where and when it was last saved to the camera; null if never.
  final String? last;
  final VoidCallback onEdit;

  /// Opens the compare screen; [onSave] writes to the camera after one
  /// confirm, without the compare screen.
  final VoidCallback onApply;
  final VoidCallback? onSave;

  static const _buttonPadding = EdgeInsets.symmetric(horizontal: AppSpacing.md);

  /// The width the bottom line needs on one row: room for the time, the
  /// two icon buttons and the save button at the current text size.
  static double _rowWidth(BuildContext context) {
    final label = TextPainter(
      text: TextSpan(
        text: '카메라에 저장',
        style: DefaultTextStyle.of(context).style.merge(_buttonText),
      ),
      textScaler: MediaQuery.textScalerOf(context),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final save = label.width + 18 + AppSpacing.sm + 2 * AppSpacing.md;
    final icons = 2 * AppBreakpoints.iconTap(context).width;
    label.dispose();
    return _minTimeWidth + icons + save + 3 * AppSpacing.sm;
  }

  static const _minTimeWidth = 64.0;

  Widget _lines() {
    // Beside the aside the slots are cards (A1-2).
    final boxed = aside != null;
    Widget line(int i) => boxed
        ? _SlotCard(slot: i + 1, recipe: recipes[i])
        : _SlotLine(slot: i + 1, recipe: recipes[i]);
    final lines = [
      for (var i = 0; i < recipes.length; i++)
        stagger ? Reveal(index: i, child: line(i)) : line(i),
    ];
    if (columns < 2) return Column(children: lines);
    final split = (lines.length + 1) ~/ 2;
    final gap = boxed ? AppSpacing.sm : 0.0;
    final rows = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: boxed ? AppSpacing.sm : AppSpacing.xl,
      children: [
        Expanded(
          child: Column(spacing: gap, children: lines.sublist(0, split)),
        ),
        Expanded(
          child: Column(spacing: gap, children: lines.sublist(split)),
        ),
      ],
    );
    return boxed
        ? Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              0,
            ),
            child: rows,
          )
        : rows;
  }

  static const _buttonText = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: onCamera ? AppColors.lineStrong : AppColors.line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (head) _CardHead(name: name, recipes: recipes, onCamera: onCamera),
          _withAside(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                  child: _lines(),
                ),
                if (photos case final photos?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.md,
                    ),
                    child: photos,
                  ),
                _footer(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// [main] with [aside] at its right, a line between them as tall as the
  /// taller of the two.
  Widget _withAside(Widget main) {
    final aside = this.aside;
    if (aside == null) return main;
    return Stack(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: main),
            SizedBox(width: LoadoutAside.width, child: aside),
          ],
        ),
        const Positioned(
          top: 0,
          bottom: 0,
          right: LoadoutAside.width,
          child: VerticalDivider(width: 1),
        ),
      ],
    );
  }

  Widget _footer() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
        ),
        // Large text or a narrow card: the time goes on a line of its
        // own so the buttons keep their room.
        child: LayoutBuilder(
          builder: (context, constraints) {
            final last = this.last;
            final time = Text(
              last ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.3,
                color: AppColors.textMuted,
              ),
            );
            final save = FilledButton.icon(
              onPressed: onSave,
              style: FilledButton.styleFrom(
                padding: _buttonPadding,
                textStyle: DefaultTextStyle.of(context).style
                    .merge(_buttonText),
              ),
              icon: const MotionIcon(AppIcons.camera, size: 18),
              label: const Text(
                '카메라에 저장',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
            final buttons = [
              AppIconButton(
                label: '수정',
                onPressed: onEdit,
                icon: const MotionIcon(AppIcons.pencilSimple),
              ),
              AppIconButton(
                label: '비교',
                onPressed: onApply,
                icon: const MotionIcon(AppIcons.arrowsLeftRight),
              ),
              Flexible(child: save),
            ];
            if (constraints.maxWidth >= _rowWidth(context)) {
              return Row(
                spacing: AppSpacing.sm,
                // The row has room for all of it, so the buttons keep
                // to the right edge however wide the card is.
                children: [
                  Expanded(child: last == null ? const SizedBox() : time),
                  ...buttons.take(2),
                  save,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.xs,
              children: [
                ?(last == null ? null : time),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  spacing: AppSpacing.sm,
                  children: buttons,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 실버 판 머리: 세트 이름, 지금 카메라에 든 세트 표시, 마크의 슬롯 홈(C1–C7 점).
class _CardHead extends StatelessWidget {
  const _CardHead({
    required this.name,
    required this.recipes,
    required this.onCamera,
  });

  final String name;
  final List<Recipe?> recipes;
  final bool onCamera;

  @override
  Widget build(BuildContext context) {
    final filled = recipes.where((r) => r != null).length;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: const BoxDecoration(gradient: AppDecor.plate),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: [
          Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.plateText,
                  ),
                ),
              ),
              // Matches the last read C1–C7 snapshot from the camera.
              if (onCamera)
                const Tooltip(
                  message: '마지막으로 확인한 사용자 설정과 같음',
                  child: Text(
                    '카메라',
                    style: TextStyle(
                      fontFamily: AppType.dialFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                      color: AppColors.plateMuted,
                    ),
                  ),
                ),
            ],
          ),
          Semantics(
            label: '슬롯 $filled개에 레시피',
            container: true,
            excludeSemantics: true,
            child: Container(
              height: 14,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.plateText,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Row(
                spacing: AppSpacing.md,
                children: [
                  for (var i = 0; i < recipes.length; i++)
                    _GrooveDot(
                      lit: onCamera && i == 0,
                      filled: recipes[i] != null,
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 슬롯 홈의 점: 레시피가 든 슬롯은 흰 점, 빈 슬롯은 어두운 점. 지금 카메라에 든 세트는 첫 점이 빨강.
class _GrooveDot extends StatelessWidget {
  const _GrooveDot({required this.lit, required this.filled});

  final bool lit;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: lit
            ? AppColors.accent
            : filled
            ? AppColors.text
            : AppColors.lineStrong,
        boxShadow: lit
            ? [
                BoxShadow(
                  color: AppColors.accent.withValues(alpha: 0.8),
                  blurRadius: 6,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }
}

/// 카드 안의 슬롯 한 줄: 슬롯 번호, 레시피 이름(없으면 비움), 필름 이름.
class _SlotLine extends StatelessWidget {
  const _SlotLine({required this.slot, required this.recipe});

  final int slot;
  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final recipe = this.recipe;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Row(
          spacing: AppSpacing.md,
          children: [
            SizedBox(
              // Grows with the text size so "C2" never breaks in two.
              width: MediaQuery.textScalerOf(context).scale(22),
              child: Text(
                'C$slot',
                style: const TextStyle(
                  fontFamily: AppType.dialFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDim,
                ),
              ),
            ),
            Expanded(
              // Name left, film at the right edge (Figma 26:2); both shrink.
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                spacing: AppSpacing.md,
                children: [
                  Flexible(
                    child: Text(
                      recipe?.name ?? '비워 둠',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: recipe == null
                            ? FontWeight.w500
                            : FontWeight.w600,
                        color: recipe == null
                            ? AppColors.textDim
                            : AppColors.text,
                      ),
                    ),
                  ),
                  if (recipe != null)
                    Flexible(
                      child: Text(
                        filmOf(recipe.values),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textDim,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One of an unfolded set's C1–C7 as a card on wide windows (A1-2): the C
/// number, the recipe's colour and name over its film. An empty slot has a
/// quiet border.
class _SlotCard extends StatelessWidget {
  const _SlotCard({required this.slot, required this.recipe});

  final int slot;
  final Recipe? recipe;

  @override
  Widget build(BuildContext context) {
    final recipe = this.recipe;
    final color = recipe == null ? null : filmColor(recipe);
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: recipe == null ? null : AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: recipe == null ? AppColors.divider : AppColors.line,
        ),
      ),
      child: Row(
        spacing: AppSpacing.md,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(22),
            child: Text(
              'C$slot',
              style: const TextStyle(
                fontFamily: AppType.dialFamily,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textDim,
              ),
            ),
          ),
          Expanded(
            child: recipe == null
                ? const Text(
                    '비워 둠',
                    style: TextStyle(fontSize: 14, color: AppColors.textDim),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Row(
                        spacing: AppSpacing.sm,
                        children: [
                          if (color != null)
                            SizedBox.square(
                              dimension: 8,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          Flexible(
                            child: Text(
                              recipe.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        filmOf(recipe.values),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textDim,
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

/// A set on the shelf: its canister, then its name. Picking it lights the
/// canister (A2) and brings it into focus while the others step back (A4).
class _ShelfCanister extends StatelessWidget {
  const _ShelfCanister({
    super.key,
    required this.name,
    required this.colors,
    required this.picked,
    required this.onCamera,
    required this.onTap,
  });

  final String name;
  final List<Color?> colors;
  final bool picked;
  final bool onCamera;
  final VoidCallback onTap;

  /// The canister and its padding.
  static const width = LoadoutListPage.canisterWidth + 2 * AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    final filled = colors.where((c) => c != null).length;
    return Semantics(
      button: true,
      selected: picked,
      label: '$name, 슬롯 $filled개${onCamera ? ', 카메라에 저장된 세트' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: SizedBox(
            width: LoadoutListPage.canisterWidth,
            child: Column(
              spacing: AppSpacing.sm,
              children: [
                FocusDim(
                  state: picked ? FocusDimState.focused : FocusDimState.dimmed,
                  child: FilmCanister(
                    colors: colors,
                    selected: picked,
                    width: LoadoutListPage.canisterWidth,
                  ),
                ),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: picked ? AppColors.text : AppColors.textMuted,
                  ),
                ),
                if (onCamera) const _CameraTag(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A set on a phone: a small canister, its name and filled-slot count.
class _CanisterRow extends StatelessWidget {
  const _CanisterRow({
    super.key,
    required this.name,
    required this.colors,
    required this.picked,
    required this.onCamera,
    required this.onTap,
  });

  final String name;
  final List<Color?> colors;
  final bool picked;
  final bool onCamera;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final filled = colors.where((c) => c != null).length;
    return Semantics(
      button: true,
      selected: picked,
      expanded: picked,
      label: '$name, 슬롯 $filled개${onCamera ? ', 카메라에 저장된 세트' : ''}',
      excludeSemantics: true,
      // Gives under the finger, then springs back (P2).
      child: PressScale(
        child: Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            side: BorderSide(color: picked ? AppColors.accent : AppColors.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: AppBreakpoints.tapHeight(context, 56),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  spacing: AppSpacing.md,
                  children: [
                    FilmCanister(
                      colors: colors,
                      selected: picked,
                      width: 30,
                      showCount: false,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (onCamera) const _CameraTag(),
                        ],
                      ),
                    ),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: '$filled'),
                          const TextSpan(
                            text: '/7',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      style: const TextStyle(
                        fontFamily: AppType.dialFamily,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The set the camera holds now (its C1–C7 match the last read).
class _CameraTag extends StatelessWidget {
  const _CameraTag();

  @override
  Widget build(BuildContext context) {
    return const Tooltip(
      message: '마지막으로 확인한 사용자 설정과 같음',
      child: Text(
        '카메라',
        style: TextStyle(
          fontFamily: AppType.dialFamily,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
          color: AppColors.textMuted,
        ),
      ),
    );
  }
}

/// The picked set's card under its shelf row, with a small point at the
/// picked canister (D1). The point slides when another canister in the same
/// row is picked.
class _Unfold extends StatelessWidget {
  const _Unfold({required this.pointAt, required this.child});

  /// The point's centre from the row's left edge.
  final double pointAt;
  final Widget child;

  static const _point = 14.0;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: _point / 2 + AppSpacing.xs,
        bottom: AppSpacing.lg,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          AnimatedPositioned(
            duration: AppMotion.of(context, AppMotion.move),
            curve: AppMotion.ease,
            left: pointAt - _point / 2,
            top: -_point / 2,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: _point,
                height: _point,
                // The card's top is the silver head.
                decoration: const BoxDecoration(
                  color: AppColors.plateHighlight,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
