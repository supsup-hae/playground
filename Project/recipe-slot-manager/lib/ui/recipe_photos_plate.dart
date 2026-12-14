import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/slot_dots.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photo_detail_page.dart';
import 'package:recipe_slot_manager/ui/photo_sources_panel.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/recipe_photo_strip.dart';
import 'package:recipe_slot_manager/design/motion.dart';

/// PHOTOS plate of a recipe (Figma 27:2): how many photos were shot with it,
/// one large with place, date and file name, and a strip to pick another.
/// The large photo opens photo detail; "모두 보기" opens them in the photos
/// tab. The recipe and loadout editors share it.
class RecipePhotosPlate extends StatefulWidget {
  const RecipePhotosPlate({
    super.key,
    required this.photos,
    required this.setup,
    required this.library,
    this.onShowAll,
  });

  /// The large photo and the file name under it. Tests find them.
  static const viewerKey = ValueKey('recipe-photos-viewer');
  static const nameKey = ValueKey('recipe-photos-name');

  /// Photos shot with the recipe, newest first.
  final List<IndexedPhoto> photos;
  final PhotosSetup setup;
  final LibraryStore library;
  final VoidCallback? onShowAll;

  @override
  State<RecipePhotosPlate> createState() => _RecipePhotosPlateState();
}

class _RecipePhotosPlateState extends State<RecipePhotosPlate> {
  var _at = 0;

  static const _maxViewerHeight = 360.0;

  @override
  void didUpdateWidget(RecipePhotosPlate old) {
    super.didUpdateWidget(old);
    // Keep showing the same photo when the list changes (a new photo was
    // indexed); if it is gone, go back to the newest.
    // Lists are rebuilt with new objects, so match by source and file id.
    final shown = _at < old.photos.length ? old.photos[_at] : null;
    final at = shown == null
        ? -1
        : widget.photos.indexWhere(
            (p) => p.sourceId == shown.sourceId && p.file.id == shown.file.id,
          );
    _at = at < 0 ? 0 : at;
  }

  PhotoEntry _entry(IndexedPhoto photo) =>
      (photo: photo, place: widget.setup.places.placeOf(photo.info?.location));

  void _openDetail() {
    final entries = [for (final photo in widget.photos) _entry(photo)];
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (_) => PhotoDetailPage(
          entry: entries[_at],
          setup: widget.setup,
          library: widget.library,
          siblings: entries,
        ),
      ),
    );
  }

  /// No photo shot with it: the empty part every screen uses (R3, N2),
  /// with the folder picker only while no folder is set up.
  Widget _empty() => ListenableBuilder(
    listenable: widget.setup.store,
    builder: (context, _) {
      final store = widget.setup.store;
      final noFolder = store.sources.isEmpty && store.photos.isEmpty;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: Center(
          child: EmptyState(
            '사진 없음',
            icon: AppIcons.images,
            action: noFolder
                ? FilledButton.icon(
                    onPressed: () =>
                        showPhotoSources(context, widget.setup, adding: true),
                    icon: const MotionIcon(AppIcons.folderOpen),
                    label: const Text('사진 폴더 고르기'),
                  )
                : null,
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final showAll = widget.onShowAll;
    return PlateCard(
      title: '사진',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.sm,
        children: [
          Text(
            '${photos.length}장',
            style: PlateCard.titleStyle.copyWith(color: AppColors.plateMuted),
          ),
          if (showAll != null && photos.isNotEmpty)
            AppIconButton(
              look: IconButtonLook.plate,
              label: '사진 모두 보기',
              onPressed: showAll,
              icon: const Icon(AppIcons.caretRight, size: 16),
            ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: photos.isEmpty
            ? _empty()
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.sm,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxHeight: _maxViewerHeight,
                    ),
                    child: AspectRatio(aspectRatio: 3 / 2, child: _viewer()),
                  ),
                  RecipePhotoStrip(
                    photos: photos,
                    thumbnails: widget.setup.thumbnails,
                    onOpen: (photo) =>
                        setState(() => _at = photos.indexOf(photo)),
                  ),
                ],
              ),
      ),
    );
  }

  /// The picked photo with arrows to step and its place, date and name.
  Widget _viewer() {
    final photos = widget.photos;
    final photo = photos[_at];
    final (:place, photo: _) = _entry(photo);
    final shotAt = photo.info?.shotAt;
    final where = [
      ?place?.cityLabel,
      if (shotAt != null) formatDate(shotAt.toLocal()),
    ].join(', ');
    Widget arrow(String tooltip, int to, IconData icon) => AppIconButton(
      look: IconButtonLook.photo,
      label: tooltip,
      onPressed: to < 0 || to >= photos.length
          ? null
          : () => setState(() => _at = to),
      icon: Icon(icon),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: ColoredBox(
        color: AppColors.background,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              button: true,
              label: '${photo.file.name} 크게 보기',
              child: OpenFrom(
                child: GestureDetector(
                  key: RecipePhotosPlate.viewerKey,
                  onTap: _openDetail,
                  // The EXIF thumbnail at once, then the whole photo read at
                  // this size over it; tap opens PhotoDetailPage.
                  child: PhotoThumbnail(
                    photo: photo,
                    thumbnails: widget.setup.thumbnails,
                    sharp: true,
                  ),
                ),
              ),
            ),
            if (photos.length > 1) ...[
              Align(
                alignment: Alignment.centerLeft,
                child: arrow('이전 사진', _at - 1, AppIcons.caretLeft),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: arrow('다음 사진', _at + 1, AppIcons.caretRight),
              ),
            ],
            Positioned(
              left: AppSpacing.sm,
              right: AppSpacing.sm,
              bottom: AppSpacing.sm,
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  if (where.isNotEmpty) _Caption(where),
                  const Spacer(),
                  _Caption(
                    photo.file.name,
                    textKey: RecipePhotosPlate.nameKey,
                    dial: true,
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

/// A small dark pill over the photo.
class _Caption extends StatelessWidget {
  const _Caption(this.text, {this.textKey, this.dial = false});

  final String text;
  final Key? textKey;
  final bool dial;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Text(
          text,
          key: textKey,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            fontFamily: dial ? AppType.dialFamily : null,
          ),
        ),
      ),
    );
  }
}
