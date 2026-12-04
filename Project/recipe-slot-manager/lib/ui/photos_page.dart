import 'dart:async';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/knob_selector.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/photo_filters.dart';
import 'package:recipe_slot_manager/ui/photo_list_view.dart';
import 'package:recipe_slot_manager/ui/photo_peek.dart';
import 'package:recipe_slot_manager/ui/photo_map_view.dart';
import 'package:recipe_slot_manager/ui/photo_sources_panel.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/place_log_list_view.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';

enum _View { list, map, logs }

/// Photo browse: list, map and log views; search; filter panels (date and
/// place, recipe, film) beside the results, or in a sheet on narrow screens.
/// The log view (loadout save records) uses only date, place and search. The
/// map can show save places too. Sources are managed in a sheet.
class PhotosPage extends StatefulWidget {
  /// How long the search waits after the last letter.
  static const typingPause = Duration(milliseconds: 250);

  static const sourcesKey = ValueKey('photos-sources');
  static const filterKey = ValueKey('photos-filter');

  const PhotosPage({
    super.key,
    required this.setup,
    required this.library,
    this.session,
  });

  final CameraSession? session;
  final PhotosSetup setup;
  final LibraryStore library;

  @override
  State<PhotosPage> createState() => _PhotosPageState();
}

class _PhotosPageState extends State<PhotosPage> {
  var _view = _View.list;

  /// Map view: show loadout save places too. A notifier so the filter sheet
  /// follows it.
  final _logsOnMap = ValueNotifier(false);
  late final _search = TextEditingController(text: _filter.value.text);
  Timer? _typing;

  PhotosSetup get _setup => widget.setup;
  ValueNotifier<PhotoFilter> get _filter => _setup.filter;

  void _update(PhotoFilter Function(PhotoFilter f) change) =>
      _filter.value = change(_filter.value);

  /// The photo shown beside the grid on wide windows ([PhotoPeek]).
  PhotoEntry? _picked;

  /// [_picked] when it is still among [entries], else the newest.
  PhotoEntry? _peekOf(List<PhotoEntry> entries) {
    final picked = _picked;
    if (picked == null) return entries.firstOrNull;
    return entries
            .where(
              (e) =>
                  e.photo.sourceId == picked.photo.sourceId &&
                  e.photo.file.id == picked.photo.file.id,
            )
            .firstOrNull ??
        entries.firstOrNull;
  }

  /// Opens [entry]; [shown] lets the detail step through the same list.
  void _open(PhotoEntry entry, List<PhotoEntry> shown) =>
      Navigator.of(context).push(
        AppPageRoute<void>(
          builder: (_) => PhotoDetailPage(
            entry: entry,
            setup: _setup,
            library: widget.library,
            session: widget.session,
            siblings: shown,
          ),
        ),
      );

  void _openSources({bool adding = false}) => showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    // 시트 안의 알림이 시트 뒤에 가리지 않도록 시트에 따로 메신저를 둔다.
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: PhotoSourcesPanel(setup: _setup, startAdding: adding),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    _typing?.cancel();
    _search.dispose();
    _logsOnMap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _setup.store,
        _setup.places,
        _setup.logs,
        widget.library,
        _filter,
        _logsOnMap,
      ]),
      builder: (context, _) {
        final filter = _filter.value;
        final photos = _setup.store.photos;
        final logs = _setup.logs.logs;
        final showLogs = _view == _View.logs;
        final recipes = widget.library.recipes;
        final entries = queryPhotos(
          photos,
          _setup.places,
          filter,
          recipes: recipes,
          past: widget.library.pastValuesOf,
        );
        final logEntries = queryPlaceLogs(logs, _setup.places, filter);
        final usages = recipeHub(
          photos,
          recipes,
          past: widget.library.pastValuesOf,
        ).recipes;
        final active = activeFilters(filter, usages, logs: showLogs);
        // Nothing to filter until a folder is picked (R3).
        final none = !showLogs && _noPhotos;
        return LayoutBuilder(
          builder: (context, constraints) {
            final aside = constraints.maxWidth >= _asideWidth && !none;
            final peek =
                constraints.maxWidth >= AppBreakpoints.wide &&
                    _view == _View.list &&
                    !none
                ? _peekOf(entries)
                : null;
            final main = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!none)
                  _countRow(
                    showLogs
                        ? '기록 ${logEntries.length}개'
                        : '${entries.length}장',
                    active,
                  ),
                Expanded(child: _body(entries, logEntries, peek: peek)),
              ],
            );
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(
                  showLogs: showLogs,
                  filterCount: aside ? null : active.length,
                ),
                ListenableBuilder(
                  listenable: _setup.indexer,
                  builder: (context, _) => switch (_setup.indexer.progress) {
                    final progress? => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _progress(progress),
                    ),
                    null => const SizedBox.shrink(),
                  },
                ),
                Expanded(
                  child: aside
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: _panelWidth,
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  AppSpacing.sm,
                                  0,
                                  AppSpacing.lg,
                                ),
                                children: [_panels(usages)],
                              ),
                            ),
                            Expanded(child: main),
                            if (peek != null) ...[
                              const VerticalDivider(width: 1),
                              SizedBox(
                                width: PhotoPeek.width,
                                child: PhotoPeek(
                                  entry: peek,
                                  thumbnails: _setup.thumbnails,
                                  library: widget.library,
                                  session: widget.session,
                                  onOpen: () => _open(peek, entries),
                                ),
                              ),
                            ],
                          ],
                        )
                      : main,
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// The filter panels for the current view and filter.
  Widget _panels([List<RecipeUsage>? usages]) {
    final filter = _filter.value;
    final photos = _setup.store.photos;
    final logs = _setup.logs.logs;
    final showLogs = _view == _View.logs;
    return PhotoFilterPanels(
      filter: filter,
      facets: showLogs
          ? placeLogFacets(logs, _setup.places, filter)
          : photoFacets(photos, _setup.places, filter),
      recipes:
          usages ??
          recipeHub(
            photos,
            widget.library.recipes,
            past: widget.library.pastValuesOf,
          ).recipes,
      noLocation: photos
          .where((p) => p.info != null && p.info!.location == null)
          .length,
      logs: showLogs,
      onChange: _update,
      logsOnMap: _view == _View.map
          ? (
              on: _logsOnMap.value,
              count: queryPlaceLogs(
                logs,
                _setup.places,
                filter,
              ).where((e) => e.log.location != null).length,
              toggle: () => _logsOnMap.value = !_logsOnMap.value,
            )
          : null,
    );
  }

  /// From this width the filter panels sit beside the results.
  static const _asideWidth = AppBreakpoints.split;
  static const _panelWidth = 260.0;

  /// Grid cells per row beside [PhotoPeek] (A1-3).
  static const _peekColumns = 5;

  /// Search, view, sources and (narrow) the filter button that opens the
  /// panels in a sheet.
  Widget _header({required bool showLogs, required int? filterCount}) {
    final search = TextField(
      controller: _search,
      decoration: InputDecoration(
        prefixIcon: const Icon(AppIcons.magnifyingGlass),
        hintText: showLogs ? '장소, 세트, 레시피 이름' : '장소, 레시피, 필름 이름',
        isDense: true,
      ),
      // Every filter change matches all photos again, so typing waits for a
      // pause instead of matching on each letter.
      onChanged: (text) {
        _typing?.cancel();
        _typing = Timer(
          PhotosPage.typingPause,
          () => _update((f) => f.copyWith(text: text)),
        );
      },
    );
    final buttons = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        KnobSelector<_View>(
          label: '보기',
          showLabel: false,
          fill: false,
          options: const [
            (_View.list, '목록'),
            (_View.map, '지도'),
            (_View.logs, '기록'),
          ],
          value: _view,
          onChanged: (view) => setState(() => _view = view),
        ),
        // Screen-wide tools as icons; a count rides on the icon as a badge.
        AppIconButton(
          key: PhotosPage.sourcesKey,
          label: '사진 폴더 ${_setup.store.sources.length}곳',
          onPressed: _openSources,
          count: _setup.store.sources.length,
          icon: const MotionIcon(AppIcons.folderSimple),
        ),
        if (filterCount case final count?)
          AppIconButton(
            key: PhotosPage.filterKey,
            label: count == 0 ? '조건으로 좁히기' : '조건으로 좁히기, $count개 켜짐',
            onPressed: _openFilters,
            count: count,
            accentBadge: true,
            icon: const MotionIcon(AppIcons.funnel),
          ),
      ],
    );
    // The head stays put while the screen under it turns.
    return StillChrome(
      child: Padding(
        padding: TabHead.padOf(context),
        child: LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth >= _oneLine
              ? Row(
                  spacing: AppSpacing.md,
                  children: [
                    TabHead.band(
                      context,
                      const Text('사진', style: AppType.screenTitle),
                    ),
                    Expanded(child: search),
                    buttons,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    TabHead.band(
                      context,
                      const Text('사진', style: AppType.screenTitle),
                    ),
                    search,
                    buttons,
                  ],
                ),
        ),
      ),
    );
  }

  /// Header fits one line from this width.
  static const _oneLine = 720.0;

  /// Narrow screens: the filter panels in a sheet that follows the filter.
  void _openFilters() => showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _filter,
          _logsOnMap,
          _setup.store,
          _setup.logs,
          widget.library,
        ]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [_panels()],
        ),
      ),
    ),
  );

  List<Widget> _progress(({String name, int done, int total}) progress) => [
    LinearProgressIndicator(
      value: progress.total == 0 ? null : progress.done / progress.total,
    ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Text(
        '${progress.name} ${progress.done} / ${progress.total}',
        style: const TextStyle(color: AppColors.textMuted),
      ),
    ),
  ];

  /// How many were found, and the filters that are on as red chips.
  Widget _countRow(String count, List<ActiveFilter> active) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.sm,
      AppSpacing.lg,
      0,
    ),
    child: Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          count,
          style: const TextStyle(
            fontFamily: AppType.dialFamily,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        for (final (:label, :off) in active)
          ActiveFilterChip(label: label, onOff: () => _update(off)),
      ],
    ),
  );

  /// No folder and no photos. Photos synced from another device are listed
  /// without a source here.
  bool get _noPhotos =>
      _setup.store.sources.isEmpty && _setup.store.photos.isEmpty;

  /// Nothing matches the filter: say so and offer to clear it.
  Widget _noMatch(String label) => EmptyArea(
    child: EmptyState(
      label,
      icon: AppIcons.funnel,
      action: OutlinedButton(
        onPressed: () {
          _search.clear();
          _filter.value = const PhotoFilter();
        },
        child: const Text('조건 지우기'),
      ),
    ),
  );

  /// With [peek] (wide windows) a tapped photo shows beside the grid
  /// instead of opening.
  Widget _body(
    List<PhotoEntry> entries,
    List<PlaceLogEntry> logs, {
    PhotoEntry? peek,
  }) {
    if (_view == _View.logs) {
      if (_setup.logs.logs.isEmpty) {
        return const EmptyArea(
          child: EmptyState('기록 없음', icon: AppIcons.mapPin),
        );
      }
      if (logs.isEmpty) return _noMatch('조건에 맞는 기록 없음');
      return PlaceLogListView(entries: logs);
    }
    if (_noPhotos) {
      // The same empty part as the other tabs, centred (R3).
      return EmptyArea(
        child: EmptyState(
          '사진 폴더 없음',
          icon: AppIcons.folderSimple,
          action: FilledButton.icon(
            onPressed: () => _openSources(adding: true),
            icon: const MotionIcon(AppIcons.folderOpen),
            label: const Text('폴더 고르기'),
          ),
        ),
      );
    }
    final mapLogs = _logsOnMap.value ? logs : const <PlaceLogEntry>[];
    if (entries.isEmpty && (_view == _View.list || mapLogs.isEmpty)) {
      return _noMatch('조건에 맞는 사진 없음');
    }
    if (_view == _View.list) {
      return PhotoListView(
        entries: entries,
        thumbnails: _setup.thumbnails,
        columns: peek == null ? null : _peekColumns,
        picked: peek,
        onOpen: peek == null
            ? (entry) => _open(entry, entries)
            : (entry) => setState(() => _picked = entry),
      );
    }
    return PhotoMapView(
      // 조건이나 기록 겹치기가 바뀌면 찾은 점에 맞춰 화면을 다시 맞춘다.
      key: ValueKey((_filter.value, _logsOnMap.value)),
      entries: entries,
      logs: mapLogs,
      thumbnails: _setup.thumbnails,
      onOpen: (entry) => _open(entry, entries),
      tiles: _setup.mapTiles,
    );
  }
}
