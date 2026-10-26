import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

/// 사진 썸네일 가로 줄. 앞에서 [limit] 장까지 보인다.
class RecipePhotoStrip extends StatelessWidget {
  const RecipePhotoStrip({
    super.key,
    required this.photos,
    required this.thumbnails,
    required this.onOpen,
    this.limit = 12,
  });

  final List<IndexedPhoto> photos;
  final PhotoThumbnails thumbnails;
  final ValueChanged<IndexedPhoto> onOpen;
  final int limit;

  static const height = 88.0;

  @override
  Widget build(BuildContext context) {
    final shown = photos.take(limit).toList();
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: shown.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (_, i) => SizedBox.square(
          dimension: height,
          child: PhotoThumbnail(
            photo: shown[i],
            thumbnails: thumbnails,
            onTap: () => onOpen(shown[i]),
          ),
        ),
      ),
    );
  }
}
