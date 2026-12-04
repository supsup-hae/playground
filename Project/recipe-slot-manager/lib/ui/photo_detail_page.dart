import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/save_popup.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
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
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/put_in_slot.dart';
import 'package:recipe_slot_manager/ui/recipe_editor_page.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;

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
    // The same head as the other pushed screens (shared parts 3): back,
    // the file name as the title, the stepper at the right.
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: ScreenHeader(
                name,
                backLabel: '사진 목록으로',
                titleWidget: RollSwitcher(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    name,
                    key: ValueKey(name),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: AppType.dialFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
                trailing: [
                  if (_stepper() case final stepper?) ...[
                    const Spacer(),
                    stepper,
                  ],
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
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
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo on the strip (R5-E): the photo using the whole width, and one
/// line under it in the same frame: the library recipe it matches (tap to
/// edit) or import its values, the film and values, time, model and place.
/// The map loads only when the place is tapped, under the frame.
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

  /// The map is drawn under the frame once the place is tapped
  /// ([PhotoDetailPage.showMapKey]).
  var _mapShown = false;

  PhotoEntry get entry => widget.entry;
  PhotosSetup get setup => widget.setup;
  LibraryStore get library => widget.library;

  /// Wide windows leave this much under the photo for the line.
  static const _lineRoom = 120.0;
  static const _minPhoto = 240.0;
  static const _mapHeight = 280.0;

  Future<Uint8List?> _loadImage() => setup.thumbnails.whole(entry.photo);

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
            assignRecipe(
              info.recipe,
              library.recipes,
              past: library.pastValuesOf,
            ) ??
            library.recipeById(_importedId);
        // No Reveal: a frame winding in on the film strip is already moving.
        return LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= _PhotoView.wide;
            final width = constraints.maxWidth - 2 * AppSpacing.lg;
            final Widget photo = wide
                ? SizedBox(
                    height: math.max(
                      _minPhoto,
                      math.min(
                        width * 2 / 3,
                        constraints.maxHeight - 2 * AppSpacing.lg - _lineRoom,
                      ),
                    ),
                    child: GestureDetector(
                      onHorizontalDragEnd: widget.onFlick,
                      child: _photo(),
                    ),
                  )
                : AspectRatio(aspectRatio: 3 / 2, child: _photo());
            // The map on a phone does not pan, so the film strip around the
            // page follows the finger.
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: AppDecor.panel,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [photo, _line(info, recipe)],
                  ),
                ),
                if (_mapShown && info.location != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SizedBox(
                    height: _mapHeight,
                    child: _place(info, interactive: wide),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _photo() => PhotoHero(
    photo: entry.photo,
    child: Container(
      key: PhotoDetailPage.imageKey,
      color: AppColors.recess,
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
    ),
  );

  /// The version this photo was shot with, `v2  →`, and the recipe's latest
  /// when the photo is from an earlier one: `v1 · 지금 v3  →`.
  String _versionText(PhotoInfo info, Recipe recipe) {
    final versions = [for (final v in library.versionsOf(recipe.id)) v.values];
    if (versions.isEmpty) return '→';
    final shot = matchedVersion(info.recipe, versions) ?? versions.length;
    return shot == versions.length
        ? 'v$shot  →'
        : 'v$shot · 지금 v${versions.length}  →';
  }

  /// Everything about the photo on one line, wrapping on narrow screens:
  /// recipe · film · values | time · model · place, then what can be done
  /// with its values.
  Widget _line(PhotoInfo info, Recipe? recipe) {
    final session = widget.session;
    final values = recipe?.values ?? info.recipe;
    final film = filmOf(values);
    final location = info.location;
    final place = switch (entry.place?.parts) {
      final parts? when parts.isNotEmpty => parts.join(' '),
      _ => location == null ? '위치 없음' : '장소 확인 중',
    };
    const dot = Text('·', style: TextStyle(color: AppColors.textDim));
    const strong = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w700,
      color: AppColors.text,
    );
    const quiet = TextStyle(
      fontFamily: AppType.dialFamily,
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: AppColors.textMuted,
    );
    final shot = [
      ?formatShotAt(info),
      ?info.model,
      if (info.imageCount case final count?) '#$count',
    ];
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          switch (recipe) {
            final recipe? => InkWell(
              onTap: () => _editRecipe(recipe),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: AppSpacing.sm,
                children: [
                  Text(recipe.name, style: strong),
                  Text(_versionText(info, recipe), style: quiet),
                ],
              ),
            ),
            null => const Text(
              '이름 없는 설정',
              style: TextStyle(fontSize: 14, color: AppColors.textMuted),
            ),
          },
          if (film.isNotEmpty) ...[dot, Text(film, style: strong)],
          for (final value in valuesSummary(values, take: 6)) ...[
            dot,
            Text(value, style: quiet),
          ],
          const Text('|', style: TextStyle(color: AppColors.line)),
          for (final (i, text) in shot.indexed) ...[
            if (i > 0) dot,
            Text(text, style: quiet),
          ],
          if (location == null)
            Text(place, style: quiet)
          else
            ActionChip(
              key: PhotoDetailPage.showMapKey,
              avatar: const Icon(AppIcons.mapTrifold, size: 16),
              // Map tiles tell the tile server roughly where the photo was
              // taken, so they load only when asked for.
              label: Text(_mapShown ? '$place · 지도 닫기' : '$place · 지도'),
              onPressed: () => setState(() => _mapShown = !_mapShown),
            ),
          if (recipe == null)
            FilledButton.icon(
              onPressed: info.recipe.isEmpty || _importing
                  ? null
                  : () => _importRecipe(info),
              icon: const MotionIcon(AppIcons.downloadSimple, size: 18),
              label: const Text('레시피로 가져오기'),
            ),
          if (session != null && info.recipe.isNotEmpty)
            OutlinedButton.icon(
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
        ],
      ),
    );
  }

  /// A map with a pin where the photo was taken, filling the height left.
  /// [interactive] false keeps a page scroll from being caught by the map.
  Widget _place(PhotoInfo info, {bool interactive = true}) {
    final location = info.location;
    final name = switch (entry.place?.parts) {
      final parts? when parts.isNotEmpty => parts.join(' '),
      _ => location == null ? '위치 없음' : '장소 확인 중',
    };
    return PlateCard(
      key: PhotoDetailPage.placeKey,
      title: '장소',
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
                          point: LatLng(location.latitude, location.longitude),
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
      child: Text(photo.fromOtherDevice ? '현재 기기에 없는 사진입니다' : '사진을 열 수 없습니다'),
    ),
  );
}
