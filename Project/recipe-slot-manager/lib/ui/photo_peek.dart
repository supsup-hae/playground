import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/motion_icon.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/recipe_match.dart';
import 'package:recipe_slot_manager/ui/formats.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';
import 'package:recipe_slot_manager/ui/put_in_slot.dart';
import 'package:recipe_slot_manager/ui/slot_editor.dart';

/// The picked photo beside the photo grid on wide windows (decided A1-3,
/// 2026-12-03): the photo, its recipe and values, when and where, and what
/// can be done with it. The grid stays in view while photos are compared.
class PhotoPeek extends StatelessWidget {
  const PhotoPeek({
    super.key,
    required this.entry,
    required this.thumbnails,
    required this.library,
    required this.onOpen,
    this.session,
  });

  final PhotoEntry entry;
  final PhotoThumbnails thumbnails;
  final LibraryStore library;
  final CameraSession? session;

  /// Opens the photo detail page.
  final VoidCallback onOpen;

  static const width = 360.0;
  static const openKey = ValueKey('photo-peek-open');
  static const photoKey = ValueKey('photo-peek-photo');
  static const putInSlotKey = ValueKey('photo-peek-put-in-slot');

  static const _strong = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
  static const _quiet = TextStyle(fontSize: 13, color: AppColors.textMuted);

  @override
  Widget build(BuildContext context) {
    final photo = entry.photo;
    final info = photo.info ?? const PhotoInfo();
    final session = this.session;
    return ListenableBuilder(
      listenable: library,
      builder: (context, _) {
        final recipe = assignRecipe(
          info.recipe,
          library.recipes,
          past: library.pastValuesOf,
        );
        final values = recipe?.values ?? info.recipe;
        final film = filmOf(values);
        final place = switch (entry.place?.parts) {
          final parts? when parts.isNotEmpty => parts.join(' '),
          _ => info.location == null ? '위치 없음' : '장소 확인 중',
        };
        final shot = [?formatShotAt(info), ?info.model].join(' · ');
        final summary = valuesSummary(values, take: 6).join(' · ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: AspectRatio(
                      aspectRatio: 3 / 2,
                      child: PhotoThumbnail(
                        key: ValueKey(
                          'peek-${photo.sourceId}/${photo.file.id}',
                        ),
                        tapKey: photoKey,
                        photo: photo,
                        thumbnails: thumbnails,
                        sharp: true,
                        onTap: onOpen,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(photo.file.name, style: _strong),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    [
                      recipe?.name ?? '이름 없는 설정',
                      film,
                    ].where((s) => s.isNotEmpty).join(' · '),
                    style: _quiet.copyWith(color: AppColors.text),
                  ),
                  if (summary.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(summary, style: _quiet),
                  ],
                  if (shot.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(shot, style: _quiet),
                  ],
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    spacing: AppSpacing.xs,
                    children: [
                      const Icon(
                        AppIcons.mapPin,
                        size: 16,
                        color: AppColors.textMuted,
                      ),
                      Expanded(child: Text(place, style: _quiet)),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                0,
                AppSpacing.lg,
                AppSpacing.lg,
              ),
              child: ActionRow(
                children: [
                  OutlinedButton(
                    key: openKey,
                    onPressed: onOpen,
                    child: const Text('크게 보기'),
                  ),
                  if (session != null && info.recipe.isNotEmpty)
                    FilledButton.icon(
                      key: putInSlotKey,
                      onPressed: () => putInSlot(
                        context,
                        session,
                        name:
                            recipe?.name ??
                            p.basenameWithoutExtension(photo.file.name),
                        values: acceptedValues(info.recipe),
                      ),
                      icon: const MotionIcon(AppIcons.camera, size: 18),
                      label: const Text('카메라에 저장'),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
