import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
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
import 'package:recipe_slot_manager/ui/loadout_editor_page.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';

enum _Sort { recent, name }

/// 상황별 세트 목록. 카드마다 C1–C7 레시피와 최근 카메라에 저장한 곳·때를 보이고,
/// 편집하거나 카메라와 비교한 뒤 저장한다. 시안: `LoadoutListScreen`.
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

  /// 카드 하나의 가장 작은 폭. 넓은 창에서는 카드를 두 줄 이상으로 놓는다.
  static const minCardWidth = 480.0;

  static Key cardKey(String loadoutId) => ValueKey('loadout-card-$loadoutId');

  @override
  State<LoadoutListPage> createState() => _LoadoutListPageState();
}

class _LoadoutListPageState extends State<LoadoutListPage> {
  var _sort = _Sort.recent;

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

  /// `시부야구   10. 26  21:40`. 장소 이름을 모르면 때만, 기록이 없으면 `—`.
  String _lastText(PlaceLog? log) {
    if (log == null) return '—';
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
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: EmptyState(
                          '세트 없음',
                          icon: AppIcons.stack,
                          action: FilledButton.icon(
                            onPressed: _create,
                            icon: const MotionIcon(AppIcons.plus),
                            label: const Text('새 세트'),
                          ),
                        ),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, constraints) =>
                          _grid(constraints.maxWidth, loadouts, latest),
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _grid(
    double maxWidth,
    List<Loadout> loadouts,
    Map<String, PlaceLog> latest,
  ) {
    const gap = AppSpacing.md;
    final inner = maxWidth - AppSpacing.lg * 2;
    final columns = math.max(
      1,
      ((inner + gap) / (LoadoutListPage.minCardWidth + gap)).floor(),
    );
    final width = (inner - gap * (columns - 1)) / columns;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (index, loadout) in loadouts.indexed)
            SizedBox(
              width: width,
              child: Reveal(
                key: ValueKey('reveal-${loadout.id}'),
                index: index,
                child: _card(loadout, latest),
              ),
            ),
        ],
      ),
    );
  }

  Widget _card(Loadout loadout, Map<String, PlaceLog> latest) {
    final recipes = widget.library.slotRecipes(loadout);
    // Editing or applying the set grows out of its card.
    return OpenFrom(
      child: _LoadoutCard(
        key: LoadoutListPage.cardKey(loadout.id),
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
            : () => saveLoadout(
                context,
                session: widget.session,
                library: widget.library,
                loadout: loadout,
                placeLogger: widget.placeLogger,
              ),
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
    // Laid out by hand so the actions wrap under the title on narrow
    // screens; the padding and the title band match TabHead.
    return StillChrome(
      child: Padding(
        padding: TabHead.pagePadding,
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.start,
          alignment: WrapAlignment.spaceBetween,
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          children: [
            TabHead.band(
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
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _SortToggle(value: sort, onChanged: onSort),
                AppIconButton(
                  look: IconButtonLook.outline,
                  label: '새 세트',
                  onPressed: onCreate,
                  icon: const MotionIcon(AppIcons.plus),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 최근 저장·이름 정렬 세그먼트. 고른 쪽은 작은 칩 빨강.
class _SortToggle extends StatelessWidget {
  const _SortToggle({required this.value, required this.onChanged});

  final _Sort value;
  final ValueChanged<_Sort> onChanged;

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
                      AppBreakpoints.tapHeight(
                        context,
                        AppControl.desktopHeight,
                      ),
                    ),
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
  });

  final String name;
  final List<Recipe?> recipes;

  /// 지금 카메라 C1–C7 이 이 세트와 같은지.
  final bool onCamera;

  /// 최근 카메라에 저장한 곳·때.
  final String last;
  final VoidCallback onEdit;

  /// Opens the compare screen; [onSave] writes to the camera right away.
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
  static const _buttonText = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    final buttonSize = Size(
      0,
      AppBreakpoints.tapHeight(context, AppControl.desktopHeight),
    );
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
          _CardHead(name: name, recipes: recipes, onCamera: onCamera),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                for (var i = 0; i < recipes.length; i++)
                  _SlotLine(slot: i + 1, recipe: recipes[i]),
              ],
            ),
          ),
          DecoratedBox(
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
                  final time = Text(
                    last,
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
                  final buttons = [
                    AppIconButton(
                      label: '편집',
                      onPressed: onEdit,
                      icon: const MotionIcon(AppIcons.pencilSimple),
                    ),
                    AppIconButton(
                      label: '비교',
                      onPressed: onApply,
                      icon: const MotionIcon(AppIcons.arrowsLeftRight),
                    ),
                    Flexible(
                      child: FilledButton.icon(
                        onPressed: onSave,
                        style: FilledButton.styleFrom(
                          minimumSize: buttonSize,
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
                      ),
                    ),
                  ];
                  if (constraints.maxWidth >= _rowWidth(context)) {
                    return Row(
                      spacing: AppSpacing.sm,
                      children: [
                        Expanded(child: time),
                        ...buttons,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.xs,
                    children: [
                      time,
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
          ),
        ],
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
