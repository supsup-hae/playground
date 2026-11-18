import 'package:flutter/material.dart';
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
import 'package:recipe_slot_manager/ui/photo_map_view.dart';
import 'package:recipe_slot_manager/ui/photo_sources_panel.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/place_log_list_view.dart';

enum _View { list, map, logs }

/// Photo browse: list, map and log views; search; filter panels (date and
/// place, recipe, film) beside the results, or in a sheet on narrow screens.
/// The log view (loadout save records) uses only date, place and search. The
/// map can show save places too. Sources are managed in a sheet.
class PhotosPage extends StatefulWidget {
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

  PhotosSetup get _setup => widget.setup;
  ValueNotifier<PhotoFilter> get _filter => _setup.filter;

  void _update(PhotoFilter Function(PhotoFilter f) change) =>
      _filter.value = change(_filter.value);

  /// Opens [entry]; [shown] lets the detail step through the same list.
  void _open(PhotoEntry entry, List<PhotoEntry> shown) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PhotoDetailPage(
            entry: entry,
            setup: _setup,
            library: widget.library,
            session: widget.session,
            siblings: shown,
          ),
        ),
      );

  void _openSources() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    // 시트 안의 알림이 시트 뒤에 가리지 않도록 시트에 따로 메신저를 둔다.
    builder: (context) => SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.8,
      child: ScaffoldMessenger(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: PhotoSourcesPanel(setup: _setup),
        ),
      ),
    ),
  );

  @override
  void dispose() {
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
        );
        final logEntries = queryPlaceLogs(logs, _setup.places, filter);
        final usages = recipeHub(photos, recipes).recipes;
        final active = activeFilters(filter, usages, logs: showLogs);
        return LayoutBuilder(
          builder: (context, constraints) {
            final aside = constraints.maxWidth >= _asideWidth;
            final main = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _countRow(
                  showLogs ? '기록 ${logEntries.length}개' : '${entries.length}장',
                  active,
                ),
                Expanded(child: _body(entries, logEntries)),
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
      recipes: usages ?? recipeHub(photos, widget.library.recipes).recipes,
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
  static const _asideWidth = 840.0;
  static const _panelWidth = 300.0;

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
      onChanged: (text) => _update((f) => f.copyWith(text: text)),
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
        Tooltip(
          message: '사진 출처',
          child: OutlinedButton.icon(
            onPressed: _openSources,
            style: OutlinedButton.styleFrom(
              minimumSize: Size(
                0,
                AppBreakpoints.tapHeight(context, AppControl.desktopHeight),
              ),
            ),
            icon: const MotionIcon(AppIcons.folderOpen, size: 18),
            label: Text('출처 ${_setup.store.sources.length}'),
          ),
        ),
        if (filterCount case final count?)
          Semantics(
            label: count == 0 ? '거르기' : '거르기, 조건 $count개',
            button: true,
            excludeSemantics: true,
            child: OutlinedButton(
              onPressed: _openFilters,
              style: OutlinedButton.styleFrom(
                minimumSize: Size(
                  0,
                  AppBreakpoints.tapHeight(context, AppControl.desktopHeight),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.sm,
                children: [
                  const Text('거르기'),
                  if (count > 0) _CountBadge(count),
                ],
              ),
            ),
          ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth >= _oneLine
            ? Row(
                spacing: AppSpacing.md,
                children: [
                  const Text('사진', style: AppType.screenTitle),
                  Expanded(child: search),
                  buttons,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  const Text('사진', style: AppType.screenTitle),
                  search,
                  buttons,
                ],
              ),
      ),
    );
  }

  /// Header fits one line from this width.
  static const _oneLine = 720.0;

  /// Narrow screens: the filter panels in a sheet that follows the filter.
  void _openFilters() => showModalBottomSheet<void>(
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

  Widget _body(List<PhotoEntry> entries, List<PlaceLogEntry> logs) {
    if (_view == _View.logs) {
      if (_setup.logs.logs.isEmpty) {
        return const _Message('아직 기록이 없습니다');
      }
      if (logs.isEmpty) return const _Message('조건에 맞는 기록이 없습니다');
      return PlaceLogListView(entries: logs);
    }
    // Photos synced from another device are listed without a source here.
    if (_setup.store.sources.isEmpty && _setup.store.photos.isEmpty) {
      // On the left edge from the top, with its one action under it.
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Align(
          alignment: Alignment.topLeft,
          child: EmptyState(
            '사진 출처가 없습니다',
            action: OutlinedButton.icon(
              onPressed: _openSources,
              icon: const MotionIcon(AppIcons.plus),
              label: const Text('출처 추가'),
            ),
          ),
        ),
      );
    }
    final mapLogs = _logsOnMap.value ? logs : const <PlaceLogEntry>[];
    if (entries.isEmpty && (_view == _View.list || mapLogs.isEmpty)) {
      return const _Message('조건에 맞는 사진이 없습니다');
    }
    if (_view == _View.list) {
      return PhotoListView(
        entries: entries,
        thumbnails: _setup.thumbnails,
        onOpen: (entry) => _open(entry, entries),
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

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(text, style: const TextStyle(color: AppColors.textMuted)),
  );
}

/// The red count on the filter button.
class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minWidth: 20),
    height: 20,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
    decoration: const BoxDecoration(
      color: AppColors.chip,
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.pill)),
    ),
    child: Text(
      '$count',
      style: const TextStyle(
        fontFamily: AppType.dialFamily,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.onChip,
      ),
    ),
  );
}
