import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photo_map_view.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/put_in_slot.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// 사진을 원본 전체로 읽을 때의 상한.
const _wholeFile = 64 * 1024 * 1024;

/// One photo, and with [siblings] the photos around it on a film strip:
/// the head stays still while the strip winds to the next or previous photo
/// under a finger or the arrows, and only the file name and the position
/// roll over (`design/canvas/MotionSystem.dc.html` ②).
class PhotoDetailPage extends StatefulWidget {
  const PhotoDetailPage({
    super.key,
    required this.entry,
    required this.setup,
    required this.library,
    this.session,
    this.siblings = const [],
  });

  /// With it the RECIPE plate offers to put the photo's values in a slot.
  final CameraSession? session;

  final PhotoEntry entry;
  final PhotosSetup setup;
  final LibraryStore library;

  /// The list [entry] was opened from. With it the head shows the position
  /// and steps to the photo before or after (Figma 32:2).
  final List<PhotoEntry> siblings;

  static const putInSlotKey = ValueKey('photo-put-in-slot');
  static const imageKey = ValueKey('photo-detail-image');
  static const placeKey = ValueKey('photo-detail-place');
  static const showMapKey = ValueKey('photo-detail-show-map');

  @override
  State<PhotoDetailPage> createState() => _PhotoDetailPageState();
}

class _PhotoDetailPageState extends State<PhotoDetailPage> {
  /// The photos on the strip: the list it was opened from, or just this one.
  late final List<PhotoEntry> _all = _start < 0
      ? [widget.entry]
      : widget.siblings;
  late final int _start = widget.siblings.indexWhere(
    (e) => e.photo == widget.entry.photo,
  );
  late var _at = math.max(_start, 0);
  late final _film = FilmController(initialPage: _at);

  bool get _inList => _start >= 0 && _all.length > 1;

  @override
  void dispose() {
    _film.dispose();
    super.dispose();
  }

  void _step(int by) => _film.advance(context, by, _all.length);

  /// Wide windows: the map beside the photo pans, so the strip does not
  /// follow the finger; a sideways flick over the photo steps instead.
  void _flick(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (speed.abs() < _flickSpeed) return;
    _step(speed < 0 ? 1 : -1);
  }

  static const _flickSpeed = 200.0;

  /// `3 / 184` with the photo before and after; null outside a list.
  Widget? _stepper() {
    if (!_inList) return null;
    Widget step(String tooltip, int by, IconData icon) {
      final to = _at + by;
      return AppIconButton(
        label: tooltip,
        onPressed: to < 0 || to >= _all.length ? null : () => _step(by),
        icon: Icon(icon),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: '${_all.length}장 중 ${_at + 1}번째',
            excludeSemantics: true,
            child: RollSwitcher(
              child: Text(
                '${_at + 1} / ${_all.length}',
                key: ValueKey(_at),
                style: AppType.label.copyWith(fontFamily: AppType.dialFamily),
              ),
            ),
          ),
          step('이전 사진', -1, AppIcons.caretLeft),
          step('다음 사진', 1, AppIcons.caretRight),
        ],
      ),
    );
  }

  Widget _view(int index, {required bool wide}) => _PhotoView(
    key: ValueKey(_all[index].photo),
    entry: _all[index],
    setup: widget.setup,
    library: widget.library,
    session: widget.session,
    onFlick: wide && _inList ? _flick : null,
  );

  @override
  Widget build(BuildContext context) {
    final name = _all[_at].photo.file.name;
    return Scaffold(
      appBar: AppBar(
        leading: const AppBarBack(label: '사진 목록으로'),
        title: RollSwitcher(
          alignment: Alignment.centerLeft,
          child: Text(
            name,
            key: ValueKey(name),
            style: const TextStyle(
              fontFamily: AppType.dialFamily,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ),
        actions: [?_stepper()],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= _PhotoView.wide;
          if (!_inList) return _view(_at, wide: wide);
          return FilmStrip(
            controller: _film,
            count: _all.length,
            followFinger: !wide,
            onChanged: (i) => setState(() => _at = i),
            itemBuilder: (context, i) => _view(i, wide: wide),
          );
        },
      ),
    );
  }
}

/// One photo on the strip: the photo, and beside it SHOT (time, model, frame
/// number), RECIPE (the library recipe it matches, or import its values) and
/// PLACE (a map filling the height left). On wide screens the info column is
/// as tall as the photo (`design/canvas/PhotoDetailScreen.dc.html`).
class _PhotoView extends StatefulWidget {
  const _PhotoView({
    super.key,
    required this.entry,
    required this.setup,
    required this.library,
    this.session,
    this.onFlick,
  });

  final PhotoEntry entry;
  final PhotosSetup setup;
  final LibraryStore library;
  final CameraSession? session;

  /// A sideways flick over the photo (wide windows).
  final GestureDragEndCallback? onFlick;

  /// Side by side from this width.
  static const wide = AppBreakpoints.split;

  @override
  State<_PhotoView> createState() => _PhotoViewState();
}

class _PhotoViewState extends State<_PhotoView> {
  /// The full photo is read once, when the page is built.
  late final _image = _loadImage();

  /// Width the photo is decoded at.
  static const _decodeWidth = 2048;

  @override
  void dispose() {
    // The image cache would keep the decoded photo and its file bytes after
    // the page is gone; swiping through photos would pile them up.
    // A photo that could not be read has nothing cached: ignore its error.
    _image.then((bytes) async {
      if (bytes == null) return;
      await ResizeImage(MemoryImage(bytes), width: _decodeWidth).evict();
    }).ignore();
    super.dispose();
  }

  /// The recipe imported from this page, kept in case it does not match the
  /// photo exactly (values the camera menu does not take are dropped).
  String? _importedId;
  var _importing = false;

  /// The map is drawn once asked for ([PhotoDetailPage.showMapKey]).
  var _mapShown = false;

  PhotoEntry get entry => widget.entry;
  PhotosSetup get setup => widget.setup;
  LibraryStore get library => widget.library;

  /// Side by side from this width.
  static const _wide = _PhotoView.wide;
  static const _asideWidth = 320.0;

  /// The info column is never shorter than this, so the map keeps room.
  static const _minAside = 440.0;

  Future<Uint8List?> _loadImage() async {
    final photo = entry.photo;
    final source = setup.store.sourceById(photo.sourceId);
    final reader = source == null ? null : setup.indexer.readers[source.kind];
    if (source == null || reader == null) return null;
    // Only as much as the file holds, not the whole cap.
    final size = photo.file.size;
    final head = await reader.readHead(
      source,
      photo.file,
      length: size > 0 && size < _wholeFile ? size : _wholeFile,
    );
    return head.bytes;
  }

  Future<void> _importRecipe(PhotoInfo info) async {
    if (_importing) return;
    final imported = importedRecipe(
      name: p.basenameWithoutExtension(entry.photo.file.name),
      values: info.recipe,
      source: ImportSource.exif,
    );
    setState(() => _importing = true);
    final Recipe saved;
    try {
      saved = await library.saveRecipe(imported.recipe);
    } on FileSystemException catch (e) {
      if (!mounted) return;
      setState(() => _importing = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('저장하지 못했습니다: ${e.message}')));
      return;
    }
    if (!mounted) return;
    setState(() {
      _importing = false;
      _importedId = saved.id;
    });
    showSavePopup(context, big: 'v1', sweep: true, done: '가져오기 완료');
  }

  void _editRecipe(Recipe recipe) => Navigator.of(context).push(
    AppPageRoute<void>(
      builder: (_) => RecipeEditorPage(
        library: library,
        recipe: recipe,
        isNew: false,
        session: widget.session,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final info = entry.photo.info ?? const PhotoInfo();
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final recipe =
            assignRecipe(info.recipe, library.recipes) ??
            library.recipeById(_importedId);
        // No Reveal: a frame winding in on the film strip is already moving.
        final shot = _shot(info);
        final recipePlate = _recipe(info, recipe);
        return LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - 2 * AppSpacing.lg;
            if (constraints.maxWidth < _wide) {
              // The map here does not pan, so the film strip around the
              // page follows the finger.
              return ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  AspectRatio(aspectRatio: 3 / 2, child: _photo()),
                  const SizedBox(height: AppSpacing.md),
                  shot,
                  const SizedBox(height: AppSpacing.sm),
                  recipePlate,
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: 240,
                    child: _place(info, interactive: false),
                  ),
                ],
              );
            }
            final photoWidth = width - _asideWidth - AppSpacing.md;
            // Larger text makes the plates taller; keep room for the map.
            final height = math.max(
              photoWidth * 2 / 3,
              MediaQuery.textScalerOf(context).scale(_minAside),
            );
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                SizedBox(
                  height: height,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.md,
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onHorizontalDragEnd: widget.onFlick,
                          child: _photo(),
                        ),
                      ),
                      SizedBox(
                        width: _asideWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpacing.sm,
                          children: [
                            shot,
                            recipePlate,
                            Expanded(child: _place(info)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _photo() => Container(
    key: PhotoDetailPage.imageKey,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: AppColors.recess,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      border: Border.all(color: AppColors.divider),
    ),
    child: FutureBuilder(
      future: _image,
      builder: (context, snapshot) => switch (snapshot.data) {
        final bytes? => Image.memory(
          bytes,
          fit: BoxFit.contain,
          cacheWidth: _decodeWidth,
          errorBuilder: (_, _, _) => _NoImage(entry.photo),
        ),
        null =>
          snapshot.connectionState == ConnectionState.done
              ? _NoImage(entry.photo)
              : const Center(child: BrandSpinner(size: 28)),
      },
    ),
  );

  Widget _shot(PhotoInfo info) => PlateCard(
    title: 'SHOT',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlateValueRow(label: '촬영 시각', value: formatShotAt(info) ?? '알 수 없음'),
        PlateValueRow(label: '기종', value: info.model ?? '—'),
        PlateValueRow(
          label: '촬영 번호',
          value: switch (info.imageCount) {
            final count? => '$count',
            null => '—',
          },
        ),
      ],
    ),
  );

  /// The matching recipe's name and version (tap to edit it), or "이름 없음"
  /// with the photo's film and a button to import its values.
  Widget _recipe(PhotoInfo info, Recipe? recipe) {
    final row = switch (recipe) {
      final recipe? => InkWell(
        onTap: () => _editRecipe(recipe),
        child: _recipeRow(
          name: recipe.name,
          sub: filmOf(recipe.values),
          tail: Text(
            switch (library.versionsOf(recipe.id).length) {
              0 => '→',
              final n => 'v$n  →',
            },
            style: const TextStyle(
              fontFamily: AppType.dialFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textMuted,
            ),
          ),
        ),
      ),
      null => _recipeRow(
        name: '이름 없는 설정',
        muted: true,
        sub: switch (filmOf(info.recipe)) {
          '' => '필름 알 수 없음',
          final film => film,
        },
        tail: FilledButton.icon(
          onPressed: info.recipe.isEmpty || _importing
              ? null
              : () => _importRecipe(info),
          icon: const MotionIcon(AppIcons.downloadSimple, size: 18),
          label: const Text('레시피로 가져오기'),
        ),
      ),
    };
    final session = widget.session;
    if (session == null || info.recipe.isEmpty) {
      return PlateCard(title: 'RECIPE', child: row);
    }
    return PlateCard(
      title: 'RECIPE',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row,
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              0,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                key: PhotoDetailPage.putInSlotKey,
                onPressed: () => putInSlot(
                  context,
                  session,
                  name:
                      recipe?.name ??
                      p.basenameWithoutExtension(entry.photo.file.name),
                  values: acceptedValues(info.recipe),
                ),
                icon: const MotionIcon(AppIcons.camera, size: 18),
                label: const Text('카메라에 저장'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recipeRow({
    required String name,
    required String sub,
    required Widget tail,
    bool muted = false,
  }) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
    child: Row(
      spacing: AppSpacing.md,
      children: [
        Expanded(
          child: RecipeNameFilm(name: name, film: sub, dim: muted),
        ),
        tail,
      ],
    ),
  );

  /// A map with a pin where the photo was taken, filling the height left.
  /// [interactive] false keeps a page scroll from being caught by the map.
  Widget _place(PhotoInfo info, {bool interactive = true}) {
    final location = info.location;
    final name = switch (entry.place?.parts) {
      final parts? when parts.isNotEmpty => parts.join(' '),
      _ => location == null ? '위치 없음' : '장소 정보 확인 중',
    };
    return PlateCard(
      key: PhotoDetailPage.placeKey,
      title: 'PLACE',
      fill: true,
      child: location == null
          ? Center(
              child: Text(
                name,
                style: const TextStyle(color: AppColors.textMuted),
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                // Map tiles tell the tile server roughly where the photo
                // was taken, so they load only when asked for.
                if (setup.mapTiles && !_mapShown)
                  Align(
                    alignment: const Alignment(0, -0.4),
                    child: TextButton.icon(
                      key: PhotoDetailPage.showMapKey,
                      onPressed: () => setState(() => _mapShown = true),
                      icon: const Icon(AppIcons.mapTrifold, size: 18),
                      label: const Text('지도 보기'),
                    ),
                  )
                else
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(
                        location.latitude,
                        location.longitude,
                      ),
                      initialZoom: 14,
                      interactionOptions: InteractionOptions(
                        flags: interactive
                            ? InteractiveFlag.drag | InteractiveFlag.pinchZoom
                            : InteractiveFlag.none,
                      ),
                    ),
                    children: [
                      if (setup.mapTiles) osmTileLayer(),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(
                              location.latitude,
                              location.longitude,
                            ),
                            width: 20,
                            height: 20,
                            child: const _Pin(),
                          ),
                        ],
                      ),
                    ],
                  ),
                Positioned(
                  left: AppSpacing.sm,
                  right: AppSpacing.sm,
                  bottom: AppSpacing.sm,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.label,
                        ),
                        Text(
                          formatGeoPoint(location),
                          style: const TextStyle(
                            fontFamily: AppType.dialFamily,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Align(
                  alignment: Alignment.topRight,
                  child: OsmAttribution(),
                ),
              ],
            ),
    );
  }
}

/// Where the photo was taken: a red dot ringed with the page colour.
class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.accent,
      shape: BoxShape.circle,
      border: Border.all(color: AppColors.background, width: 3),
      boxShadow: [
        BoxShadow(
          color: AppColors.accent.withValues(alpha: 0.6),
          blurRadius: 12,
          spreadRadius: 2,
        ),
      ],
    ),
  );
}

class _NoImage extends StatelessWidget {
  const _NoImage(this.photo);

  final IndexedPhoto photo;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.surfaceRaised,
    child: Center(
      child: Text(photo.fromOtherDevice ? '현재 기기에 없는 사진' : '사진을 열 수 없습니다'),
    ),
  );
}
