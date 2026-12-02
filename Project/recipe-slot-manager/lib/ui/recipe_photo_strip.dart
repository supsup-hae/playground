import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

/// A row of photo thumbnails, the first [limit] of [photos], on a strip of
/// film: a row of sprocket holes above and below each frame. The first time
/// it is shown it winds in from the left (motion H, softened): one long
/// glide that keeps slowing ([AppMotion.drawer], 620ms), fading in over its
/// first third, each photo trailing the film by a little.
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

  /// A frame (a thumbnail) and the strip with its sprocket rows.
  static const frame = 88.0;
  static const height = frame + _band * 2;

  /// The sprocket row above and below the frames.
  static const _band = 12.0;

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
    return Container(
      height: RecipePhotoStrip.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.recess,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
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
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: shown.length,
            // Each frame carries its piece of film, so the holes scroll with
            // the photos; the photo alone trails while winding in.
            itemBuilder: (_, i) => CustomPaint(
              painter: const _Sprockets(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xs / 2,
                  RecipePhotoStrip._band,
                  AppSpacing.xs / 2,
                  RecipePhotoStrip._band,
                ),
                child: AnimatedBuilder(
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
                    dimension: RecipePhotoStrip.frame,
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
        ),
      ),
    );
  }
}

/// One frame's piece of film: eight sprocket holes in the band above and
/// below, spaced evenly so the rows run on from frame to frame.
class _Sprockets extends CustomPainter {
  const _Sprockets();

  static const _holes = 8;
  static const _hole = Size(5, 6);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AppColors.line;
    final pitch = size.width / _holes;
    const band = RecipePhotoStrip._band;
    for (final y in [
      (band - _hole.height) / 2,
      size.height - band + (band - _hole.height) / 2,
    ]) {
      for (var k = 0; k < _holes; k++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Offset(pitch * (k + 0.5) - _hole.width / 2, y) & _hole,
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Sprockets old) => false;
}
