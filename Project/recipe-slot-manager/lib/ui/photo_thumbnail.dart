import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/photo/photo_indexer.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';

/// 사진의 EXIF 썸네일(카메라가 넣은 작은 JPEG)을 앞부분 읽기로 꺼내 둔다. 최근 [capacity] 장만
/// 기억한다.
class PhotoThumbnails {
  PhotoThumbnails(this.indexer, {this.capacity = 500});

  final PhotoIndexer indexer;
  final int capacity;

  /// 넣은 순서를 지키는 맵이라 맨 앞이 가장 오래 쓰지 않은 썸네일이다.
  final _cache = <String, Future<Uint8List?>>{};

  /// 썸네일이 없거나 사진을 읽지 못하면 null. 파일 크기·수정 시각이 바뀌면 다시 읽고, 읽지
  /// 못한 사진은 기억하지 않아 다음에 다시 읽는다.
  Future<Uint8List?> of(IndexedPhoto photo) {
    final file = photo.file;
    final key = '${photo.sourceId}|${file.id}|${file.size}|${file.modifiedMs}';
    final cached = _cache.remove(key);
    final future = cached ?? _load(photo, key);
    _cache[key] = future;
    if (_cache.length > capacity) _cache.remove(_cache.keys.first);
    return future;
  }

  Future<Uint8List?> _load(IndexedPhoto photo, String key) async {
    final source = indexer.store.sourceById(photo.sourceId);
    final reader = source == null ? null : indexer.readers[source.kind];
    if (source == null || reader == null) return null;
    try {
      return readExifThumbnail(
        (await reader.readHead(source, photo.file)).bytes,
      );
    } on PhotoSourceException {
      // The removed entry is this same future; callers already await it.
      unawaited(_cache.remove(key));
      return null;
    }
  }
}

/// 정사각형 썸네일 칸. 썸네일이 없으면 사진 아이콘, 다른 기기 사진이면 "다른 기기".
class PhotoThumbnail extends StatelessWidget {
  const PhotoThumbnail({
    super.key,
    required this.photo,
    required this.thumbnails,
    this.onTap,
  });

  final IndexedPhoto photo;
  final PhotoThumbnails thumbnails;
  final VoidCallback? onTap;

  /// Shortest side from which "다른 기기" is written under the icon.
  static const _wordsFrom = 64.0;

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
        key: ValueKey('photo-${photo.file.id}'),
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 1,
          child: FutureBuilder(
            future: thumbnails.of(photo),
            builder: (context, snapshot) => switch (snapshot.data) {
              final bytes? => Image.memory(
                bytes,
                fit: BoxFit.cover,
                cacheWidth: 320,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => placeholder,
                frameBuilder: (context, image, frame, sync) => _FirstLoad(
                  id: '${photo.sourceId}|${photo.file.id}',
                  ready: sync || frame != null,
                  placeholder: placeholder,
                  child: image,
                ),
              ),
              null => placeholder,
            },
          ),
        ),
      ),
    );
  }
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
