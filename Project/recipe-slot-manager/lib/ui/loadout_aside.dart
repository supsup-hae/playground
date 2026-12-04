import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/place_log.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/photo_map_view.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';

/// Beside an unfolded set on wide windows (decided A1-2, 2026-12-03): how
/// it differs from the camera, where it was last saved, and those places on
/// a map once asked for.
class LoadoutAside extends StatefulWidget {
  const LoadoutAside({
    super.key,
    required this.recipes,
    required this.camera,
    required this.logs,
    this.photos,
  });

  /// The set's C1–C7.
  final List<Recipe?> recipes;

  /// The camera's slots as last read; null before a read.
  final List<SlotSnapshot>? camera;

  /// This set's save logs.
  final List<PlaceLog> logs;

  /// For place names and the map.
  final PhotosSetup? photos;

  static const width = 340.0;
  static const showMapKey = ValueKey('loadout-aside-show-map');

  /// Save logs listed, newest first.
  static const shownLogs = 3;

  @override
  State<LoadoutAside> createState() => _LoadoutAsideState();
}

class _LoadoutAsideState extends State<LoadoutAside> {
  var _mapShown = false;

  static const _quiet = TextStyle(fontSize: 13, color: AppColors.textMuted);
  static const _plain = TextStyle(fontSize: 14, color: AppColors.text);

  Widget _block(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Text(title, style: AppType.label),
        ...children,
      ],
    ),
  );

  Widget _line(String left, String right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: AppSpacing.md,
    children: [
      Text(left, style: _plain),
      Expanded(
        child: Text(right, textAlign: TextAlign.end, style: _quiet),
      ),
    ],
  );

  List<Widget> _compare() {
    final camera = widget.camera;
    if (camera == null) {
      return [const Text('사용자 설정을 아직 불러오지 않음', style: _quiet)];
    }
    final bySlot = {for (final s in camera) s.slot: s};
    final changed = <String>[], same = <String>[];
    for (final (i, recipe) in widget.recipes.indexed) {
      if (recipe == null) continue;
      final slot = bySlot[i + 1];
      (slot != null && recipeInSlot(recipe, slot) ? same : changed).add(
        'C${i + 1}',
      );
    }
    return [
      _line('바뀌는 슬롯', changed.isEmpty ? '없음' : changed.join(' · ')),
      _line('그대로', same.isEmpty ? '없음' : same.join(' · ')),
    ];
  }

  String _where(PlaceLog log) {
    if (log.location == null) return '위치 없음';
    final parts = widget.photos?.places.placeOf(log.location)?.parts;
    if (parts == null || parts.isEmpty) return '장소 확인 중';
    return parts.take(2).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final logs = [...widget.logs]
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    final photos = widget.photos;
    final placed = logs.where((l) => l.location != null).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _block('카메라와 비교', _compare()),
        const Divider(height: 1),
        _block('저장 기록', [
          if (logs.isEmpty) const Text('저장 기록 없음', style: _quiet),
          for (final log in logs.take(LoadoutAside.shownLogs))
            _line(formatMonthDayTime(log.localTime), _where(log)),
        ]),
        if (photos != null && placed.isNotEmpty) ...[
          const Divider(height: 1),
          _block('지도', [
            // Map tiles tell the tile server roughly where the set was
            // saved, so they load only when asked for.
            if (!_mapShown)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: LoadoutAside.showMapKey,
                  onPressed: () => setState(() => _mapShown = true),
                  icon: const MotionIcon(AppIcons.mapTrifold, size: 18),
                  label: const Text('지도 보기'),
                ),
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: SizedBox(
                  height: 200,
                  child: PhotoMapView(
                    entries: const [],
                    logs: queryPlaceLogs(
                      placed,
                      photos.places,
                      const PhotoFilter(),
                    ),
                    thumbnails: photos.thumbnails,
                    onOpen: (_) {},
                    tiles: photos.mapTiles,
                  ),
                ),
              ),
          ]),
        ],
      ],
    );
  }
}

/// The newest photos shot with a set's recipes, in one row under its
/// C1–C7; a tap opens one (A1-2).
class LoadoutPhotos extends StatelessWidget {
  const LoadoutPhotos({
    super.key,
    required this.recipes,
    required this.photos,
    required this.library,
    this.session,
  });

  final List<Recipe?> recipes;
  final PhotosSetup photos;
  final LibraryStore library;
  final CameraSession? session;

  /// Photos in the row.
  static const shown = 8;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: photos.store,
      builder: (context, _) {
        final ids = {for (final r in recipes) ?r?.id};
        final shot = <IndexedPhoto>[
          for (final usage in recipeHub(
            photos.store.photos,
            library.recipes,
            past: library.pastValuesOf,
          ).recipes)
            if (ids.contains(usage.recipe.id)) ...usage.photos,
        ];
        shot.sort((a, b) {
          final (x, y) = (a.info?.shotAt, b.info?.shotAt);
          if (x == null || y == null) {
            return x == null ? (y == null ? 0 : 1) : -1;
          }
          return y.compareTo(x);
        });
        final entries = [
          for (final photo in shot)
            (photo: photo, place: photos.places.placeOf(photo.info?.location)),
        ];
        void open(PhotoEntry entry) => Navigator.of(context).push(
          AppPageRoute<void>(
            builder: (_) => PhotoDetailPage(
              entry: entry,
              setup: photos,
              library: library,
              session: session,
              siblings: entries,
            ),
          ),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.sm,
          children: [
            Text('사진 ${entries.length}장', style: AppType.label),
            if (entries.isNotEmpty)
              Row(
                spacing: AppSpacing.xs,
                children: [
                  for (var i = 0; i < shown; i++)
                    Expanded(
                      child: i < entries.length
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              child: PhotoThumbnail(
                                photo: entries[i].photo,
                                thumbnails: photos.thumbnails,
                                onTap: () => open(entries[i]),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}
