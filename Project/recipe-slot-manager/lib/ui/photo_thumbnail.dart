import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/photo/photo_indexer.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';

/// Reading a whole photo stops at this many bytes.
const wholePhotoLimit = 64 * 1024 * 1024;

/// Keeps the EXIF thumbnails (the small JPEG the camera puts in the photo),
/// read from the start of each file, for the last [capacity] photos. Large
/// cells read the whole photo instead ([whole]).
class PhotoThumbnails {
  PhotoThumbnails(this.indexer, {this.capacity = 500});

  final PhotoIndexer indexer;
  final int capacity;

  /// 넣은 순서를 지키는 맵이라 맨 앞이 가장 오래 쓰지 않은 썸네일이다.
  final _cache = <String, Future<ExifThumbnail?>>{};

  /// 썸네일이 없거나 사진을 읽지 못하면 null. 파일 크기·수정 시각이 바뀌면 다시 읽고, 읽지
  /// 못한 사진은 기억하지 않아 다음에 다시 읽는다.
  Future<Uint8List?> of(IndexedPhoto photo) =>
      oriented(photo).then((thumbnail) => thumbnail?.bytes);

  /// [of] with the photo's EXIF orientation, which the thumbnail needs to
  /// be drawn upright.
  Future<ExifThumbnail?> oriented(IndexedPhoto photo) {
    final file = photo.file;
    final key = '${photo.sourceId}|${file.id}|${file.size}|${file.modifiedMs}';
    final cached = _cache.remove(key);
    final future = cached ?? _load(photo, key);
    _cache[key] = future;
    if (_cache.length > capacity) _cache.remove(_cache.keys.first);
    return future;
  }

  /// The whole photo file, up to [wholePhotoLimit]; null when its source
  /// is gone. Not kept: a caller decodes it and lets it go.
  Future<Uint8List?> whole(IndexedPhoto photo) async {
    final source = indexer.store.sourceById(photo.sourceId);
    final reader = source == null ? null : indexer.readers[source.kind];
    if (source == null || reader == null) return null;
    // Only as much as the file holds, not the whole cap.
    final size = photo.file.size;
    final head = await reader.readHead(
      source,
      photo.file,
      length: size > 0 && size < wholePhotoLimit ? size : wholePhotoLimit,
    );
    return head.bytes;
  }

  Future<ExifThumbnail?> _load(IndexedPhoto photo, String key) async {
    final source = indexer.store.sourceById(photo.sourceId);
    final reader = source == null ? null : indexer.readers[source.kind];
    if (source == null || reader == null) return null;
    try {
      return readOrientedExifThumbnail(
        (await reader.readHead(source, photo.file)).bytes,
      );
    } on PhotoSourceException {
      // The removed entry is this same future; callers already await it.
      unawaited(_cache.remove(key));
      return null;
    }
  }
}

/// A square thumbnail cell, turned upright by the photo's EXIF orientation.
/// Without a thumbnail a photo icon; a photo from another device says so.
/// The photo carried from a list cell to the photo page (decision B2-1):
/// the same [photo] under a [PhotoHero] at both ends flies between them,
/// growing from the cell into the page's photo and back. With reduce motion
/// it does not fly.
class PhotoHero extends StatelessWidget {
  const PhotoHero({super.key, required this.photo, required this.child});

  final IndexedPhoto photo;
  final Widget child;

  static Object tagOf(IndexedPhoto photo) =>
      ('photo', photo.sourceId, photo.file.id);

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !AppMotion.reduced(context),
    child: Hero(
      tag: tagOf(photo),
      flightShuttleBuilder: _shuttle,
      child: child,
    ),
  );

  /// The list's cell flies both ways: the page's photo may still be loading.
  static Widget _shuttle(
    BuildContext flight,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    final cell = direction == HeroFlightDirection.push ? from : to;
    // The flight is drawn in the overlay, outside any Material.
    return Material(
      type: MaterialType.transparency,
      child: IgnorePointer(child: (cell.widget as Hero).child),
    );
  }
}

class PhotoThumbnail extends StatelessWidget {
  const PhotoThumbnail({
    super.key,
    required this.photo,
    required this.thumbnails,
    this.onTap,
    this.sharp = false,
    this.tapKey,
  });

  final IndexedPhoto photo;
  final PhotoThumbnails thumbnails;
  final VoidCallback? onTap;

  /// The tap target's key; by default `photo-<file id>`, which tests find.
  final Key? tapKey;

  /// For a large cell: the whole photo is read and drawn over the small
  /// thumbnail at the cell's size once decoded.
  final bool sharp;

  /// Shortest side from which "다른 기기" is written under the icon.
  static const _wordsFrom = 64.0;

  /// With [sharp], [cell] under the whole photo.
  Widget _withWhole(Widget cell) => !sharp
      ? cell
      : Stack(
          fit: StackFit.expand,
          children: [
            cell,
            _WholePhoto(photo: photo, thumbnails: thumbnails),
          ],
        );

  @override
  Widget build(BuildContext context) {
    // Small cells (the recipe list's 40×28) have no room for the words.
    final placeholder = ColoredBox(
      color: AppColors.surfaceRaised,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final small = constraints.biggest.shortestSide < _wordsFrom;
          final icon = Icon(
            photo.fromOtherDevice ? AppIcons.devices : AppIcons.image,
            size: small ? 16 : 24,
            color: AppColors.textMuted,
          );
          return Center(
            child: photo.fromOtherDevice && !small
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      icon,
                      const Text(
                        '다른 기기',
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  )
                : icon,
          );
        },
      ),
    );
    return Semantics(
      button: onTap != null,
      label: photo.file.name,
      child: InkWell(
        key: tapKey ?? ValueKey('photo-${photo.file.id}'),
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 1,
          child: FutureBuilder(
            future: thumbnails.oriented(photo),
            builder: (context, snapshot) => switch (snapshot.data) {
              (:final bytes, :final orientation) => _withWhole(
                Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  cacheWidth: 320,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => placeholder,
                  frameBuilder: (context, image, frame, sync) => _FirstLoad(
                    id: '${photo.sourceId}|${photo.file.id}',
                    ready: sync || frame != null,
                    placeholder: placeholder,
                    child: _upright(orientation, image),
                  ),
                ),
              ),
              null => _withWhole(placeholder),
            },
          ),
        ),
      ),
    );
  }
}

/// [image] turned and mirrored as EXIF [orientation] (1–8) says, so the
/// photo stands as it was shot.
Widget _upright(int orientation, Widget image) {
  final (turns, mirror) = switch (orientation) {
    2 => (0, true),
    3 => (2, false),
    4 => (2, true),
    5 => (3, true),
    6 => (1, false),
    7 => (1, true),
    8 => (3, false),
    _ => (0, false),
  };
  final flipped = mirror ? Transform.flip(flipX: true, child: image) : image;
  return turns == 0 ? flipped : RotatedBox(quarterTurns: turns, child: flipped);
}

/// The whole photo over a large cell, decoded at the cell's size. It fades
/// in over the thumbnail; until then, or if it cannot be read, the
/// thumbnail stays.
class _WholePhoto extends StatefulWidget {
  const _WholePhoto({required this.photo, required this.thumbnails});

  final IndexedPhoto photo;
  final PhotoThumbnails thumbnails;

  /// Decode widths are rounded up to this step, so a small resize keeps the
  /// decoded image.
  static const _step = 256;
  static const _maxWidth = 2048;

  @override
  State<_WholePhoto> createState() => _WholePhotoState();
}

class _WholePhotoState extends State<_WholePhoto> {
  late Future<Uint8List?> _bytes = _read();

  /// The decoded image to drop from the cache when it is no longer shown.
  ImageProvider? _decoded;

  Future<Uint8List?> _read() =>
      widget.thumbnails.whole(widget.photo).catchError((_) => null);

  @override
  void didUpdateWidget(_WholePhoto old) {
    super.didUpdateWidget(old);
    final same =
        old.photo.sourceId == widget.photo.sourceId &&
        old.photo.file.id == widget.photo.file.id;
    if (same) return;
    _evict();
    _bytes = _read();
  }

  @override
  void dispose() {
    _evict();
    super.dispose();
  }

  // The image cache would otherwise keep each decoded photo and its file
  // bytes; stepping through a recipe's photos would pile them up.
  void _evict() {
    _decoded?.evict().ignore();
    _decoded = null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final width =
          ((constraints.maxWidth * dpr / _WholePhoto._step).ceil() *
                  _WholePhoto._step)
              .clamp(_WholePhoto._step, _WholePhoto._maxWidth);
      return FutureBuilder(
        future: _bytes,
        builder: (context, snapshot) {
          final bytes = snapshot.data;
          if (bytes == null) return const SizedBox.shrink();
          final image = ResizeImage(MemoryImage(bytes), width: width);
          if (_decoded != image) {
            _evict();
            _decoded = image;
          }
          return Image(
            image: image,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
            frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
              opacity: sync || frame != null ? 1 : 0,
              duration: AppMotion.of(context, AppMotion.fade),
              curve: AppMotion.ease,
              child: child,
            ),
          );
        },
      );
    },
  );
}

/// A thumbnail seen for the first time this run comes into focus over the
/// grey cell: a fade from a 6px blur in 200ms. One already shown (scrolling
/// back, another tab) is just there: a grid is scrolled through many times
/// a day, so only the first load moves (2026-12-01 audit, Jakub lens).
class _FirstLoad extends StatefulWidget {
  const _FirstLoad({
    required this.id,
    required this.ready,
    required this.placeholder,
    required this.child,
  });

  final String id;
  final bool ready;
  final Widget placeholder;
  final Widget child;

  /// Thumbnails already shown this run.
  static final _seen = <String>{};

  @override
  State<_FirstLoad> createState() => _FirstLoadState();
}

class _FirstLoadState extends State<_FirstLoad>
    with SingleTickerProviderStateMixin {
  late final _in = AnimationController(
    vsync: this,
    duration: AppMotion.fade,
    value: _FirstLoad._seen.contains(widget.id) ? 1 : 0,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(_FirstLoad old) {
    super.didUpdateWidget(old);
    _start();
  }

  void _start() {
    if (!widget.ready || _in.value == 1 || _in.isAnimating) return;
    _FirstLoad._seen.add(widget.id);
    if (AppMotion.of(context, AppMotion.fade) == Duration.zero) {
      _in.value = 1;
    } else {
      _in.forward();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _in,
    child: widget.child,
    builder: (context, child) {
      final t = AppMotion.ease.transform(_in.value);
      if (t == 1) return child!;
      return Stack(
        fit: StackFit.expand,
        children: [
          widget.placeholder,
          Opacity(
            opacity: t,
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: 3 * (1 - t),
                sigmaY: 3 * (1 - t),
              ),
              child: child,
            ),
          ),
        ],
      );
    },
  );
}
