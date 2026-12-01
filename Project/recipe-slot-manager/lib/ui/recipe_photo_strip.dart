import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

/// A row of photo thumbnails, the first [limit] of [photos]. The first time
/// it is shown it winds in from the left like film (motion H, softened):
/// one long glide that keeps slowing ([AppMotion.drawer], 620ms), fading in
/// over its first third, each frame trailing the film by a little.
class RecipePhotoStrip extends StatefulWidget {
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

  /// The wind-in, and how much each frame lags the one before.
  static const wind = Duration(milliseconds: 620);
  static const trail = Duration(milliseconds: 24);

  @override
  State<RecipePhotoStrip> createState() => _RecipePhotoStripState();
}

class _RecipePhotoStripState extends State<RecipePhotoStrip>
    with SingleTickerProviderStateMixin {
  // Frames past this many share its lag (they start off screen anyway).
  static const _trailing = 6;

  late final _run = AnimationController(
    vsync: this,
    duration: RecipePhotoStrip.wind + RecipePhotoStrip.trail * _trailing,
  );
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(RecipePhotoStrip old) {
    super.didUpdateWidget(old);
    _start();
  }

  void _start() {
    if (_started || widget.photos.isEmpty) return;
    _started = true;
    if (AppMotion.of(context, AppMotion.slide) == Duration.zero) {
      _run.value = 1;
    } else {
      _run.forward();
    }
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }

  /// 0–1 progress of something starting [lagMs] in, lasting the wind.
  double _at(double lagMs) {
    final total = _run.duration!.inMilliseconds;
    final t =
        (_run.value * total - lagMs) / RecipePhotoStrip.wind.inMilliseconds;
    return AppMotion.drawer.transform(t.clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.photos.take(widget.limit).toList();
    return SizedBox(
      height: RecipePhotoStrip.height,
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: _run,
          builder: (context, list) {
            final film = _at(0);
            return Opacity(
              opacity: (film / 0.3).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(-0.7 * constraints.maxWidth * (1 - film), 0),
                child: list,
              ),
            );
          },
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: shown.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
            itemBuilder: (_, i) => AnimatedBuilder(
              animation: _run,
              builder: (context, frame) {
                final lag =
                    RecipePhotoStrip.trail.inMilliseconds *
                    (i.clamp(0, _trailing) + 1);
                return Transform.translate(
                  offset: Offset(-10 * (1 - _at(lag.toDouble())), 0),
                  child: frame,
                );
              },
              child: SizedBox.square(
                dimension: RecipePhotoStrip.height,
                child: PhotoThumbnail(
                  photo: shown[i],
                  thumbnails: widget.thumbnails,
                  onTap: () => widget.onOpen(shown[i]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
