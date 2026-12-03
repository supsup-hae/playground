import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';
import 'package:recipe_slot_manager/util/serial_queue.dart';

/// 색인 요약. [byFilmSimulation] 은 필름 시뮬레이션 코드 → 사진 수, 많은 순.
typedef PhotoSummary = ({
  int total,
  int withLocation,
  int failed,
  Map<int, int> byFilmSimulation,
});

/// 사진 출처와 색인 항목을 기기의 `photos.json` 에 저장한다.
class PhotoIndexStore extends ChangeNotifier {
  PhotoIndexStore(this.directory, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Directory directory;
  final DateTime Function() _clock;
  final _sources = <String, PhotoSource>{};

  /// 출처 id → 그 출처의 항목.
  final _photos = <String, List<IndexedPhoto>>{};

  /// 다른 기기에서 받은 사진([otherDeviceSourceId]).
  final _otherDevice = <IndexedPhoto>[];

  /// The account's photo folders, as of the last sync.
  final _account = <AccountSource>[];

  /// Folders dropped here whose account record is still to be taken off.
  final _removed = <PhotoSource>[];

  /// Account records replaced here (a folder connected again under a new
  /// record) that are still to be taken off.
  final _retired = <String>{};

  /// Drive folders (account ids) dropped on this device. Another device may
  /// still keep them in the account; here they are not offered or added again
  /// until the folder is added by hand.
  final _dismissed = <String>{};

  /// At most this many removals wait for a sync.
  static const _removedCap = 100;

  /// The account's photo folders, without Drive folders dropped here or
  /// records replaced here.
  List<AccountSource> get accountSources => List.unmodifiable(
    _account.where(
      (a) => !_dismissed.contains(a.id) && !_retired.contains(a.id),
    ),
  );
  List<PhotoSource> get removedSources => List.unmodifiable(_removed);
  Set<String> get retiredAccountIds => Set.unmodifiable(_retired);

  /// 저장이 겹쳐도 쓰는 시점의 최신 상태를 순서대로 쓴다.
  final _writes = SerialQueue();

  File get _file => File(p.join(directory.path, 'photos.json'));

  /// 추가한 순서.
  List<PhotoSource> get sources => List.unmodifiable(_sources.values);

  PhotoSource? sourceById(String id) => _sources[id];

  /// Photos to show: this device's sources and photos from other devices,
  /// one per photo ([pickOne]). A kept copy without a location borrows one
  /// from another copy of the same photo.
  List<IndexedPhoto> get photos => pickOne([
    ..._photos.values.expand((list) => list),
    ..._otherDevice,
  ], _rank);

  /// Photos in this device's sources, one per photo ([pickOne]).
  List<IndexedPhoto> get localPhotos =>
      pickOne(_photos.values.expand((list) => list).toList(), _rank);

  /// Photos received from other devices, as stored.
  List<IndexedPhoto> get otherDevicePhotos => List.unmodifiable(_otherDevice);

  /// Lower comes first when copies of one photo are found: Google Drive,
  /// then other folders on this device, then other devices.
  int _rank(IndexedPhoto photo) {
    if (photo.fromOtherDevice) return 2;
    return _sources[photo.sourceId]?.isDrive == true ? 0 : 1;
  }

  /// One photo per file name (case ignored), in first-seen order. Copies
  /// whose shot times are both known and differ stay apart (camera file
  /// numbers start again after 9999); a copy without a time joins a copy of
  /// that name only when the file sizes match (the same file), and otherwise
  /// stays a photo of its own. Of the copies the one read without an error wins,
  /// then the lowest [rank], then one with a location, then the first seen.
  @visibleForTesting
  static List<IndexedPhoto> pickOne(
    List<IndexedPhoto> all,
    int Function(IndexedPhoto photo) rank,
  ) {
    // name → clusters of copies; each cluster is one photo.
    final byName = <String, List<List<IndexedPhoto>>>{};
    final order = <List<IndexedPhoto>>[];
    List<IndexedPhoto> open(String name) {
      final cluster = <IndexedPhoto>[];
      (byName[name] ??= []).add(cluster);
      order.add(cluster);
      return cluster;
    }

    DateTime? timeOf(List<IndexedPhoto> cluster) {
      for (final photo in cluster) {
        if (photo.info?.shotAt case final at?) return at;
      }
      return null;
    }

    final untimed = <IndexedPhoto>[];
    for (final photo in all) {
      final at = photo.info?.shotAt;
      if (at == null) {
        untimed.add(photo);
        continue;
      }
      final name = photo.file.name.toLowerCase();
      final clusters = byName[name] ?? const [];
      final same = clusters.where((c) => timeOf(c) == at).firstOrNull;
      (same ?? open(name)).add(photo);
    }
    for (final photo in untimed) {
      final name = photo.file.name.toLowerCase();
      final size = photo.file.size;
      final same = size <= 0
          ? null
          : byName[name]
                ?.where((c) => c.any((copy) => copy.file.size == size))
                .firstOrNull;
      (same ?? open(name)).add(photo);
    }

    int compare(IndexedPhoto a, IndexedPhoto b) {
      final failed = (a.info == null ? 1 : 0) - (b.info == null ? 1 : 0);
      if (failed != 0) return failed;
      final ranked = rank(a) - rank(b);
      if (ranked != 0) return ranked;
      final located =
          (a.info?.location == null ? 1 : 0) -
          (b.info?.location == null ? 1 : 0);
      return located;
    }

    return [
      for (final cluster in order)
        if (cluster.isNotEmpty) _best(cluster, compare),
    ];
  }

  static IndexedPhoto _best(
    List<IndexedPhoto> cluster,
    int Function(IndexedPhoto a, IndexedPhoto b) compare,
  ) {
    var best = cluster.first;
    for (final photo in cluster.skip(1)) {
      if (compare(photo, best) < 0) best = photo;
    }
    if (best.info != null && best.info!.location == null) {
      for (final photo in cluster) {
        if (photo.info?.location case final location?) {
          return _withLocation(best, location);
        }
      }
    }
    return best;
  }

  /// Key a photo has on every device: file name (lower case) and shot time.
  /// Remote rows are stored under it. Null without a shot time.
  static String? photoKey(IndexedPhoto photo) => switch (photo.info?.shotAt) {
    final shotAt? =>
      '${photo.file.name.toLowerCase()}|${shotAt.toIso8601String()}',
    null => null,
  };

  static IndexedPhoto _withLocation(IndexedPhoto photo, GeoPoint location) {
    final info = photo.info!;
    return IndexedPhoto(
      sourceId: photo.sourceId,
      file: photo.file,
      info: PhotoInfo(
        shotAt: info.shotAt,
        utcOffset: info.utcOffset,
        location: location,
        model: info.model,
        imageCount: info.imageCount,
        recipe: info.recipe,
      ),
      locationRedacted: photo.locationRedacted,
    );
  }

  List<IndexedPhoto> photosOf(String sourceId) =>
      List.unmodifiable(_photos[sourceId] ?? const <IndexedPhoto>[]);

  /// [localPhotos] 기준이라 같은 사진은 한 번 세고, 다른 기기 사진은 세지 않는다.
  PhotoSummary get summary {
    final all = localPhotos;
    final counts = <int, int>{};
    for (final photo in all) {
      final code = photo.info?.recipe['filmSimulation']?.toInt();
      if (code != null) counts[code] = (counts[code] ?? 0) + 1;
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return (
      total: all.length,
      withLocation: all.where((p) => p.info?.location != null).length,
      failed: all.where((p) => p.error != null).length,
      byFilmSimulation: Map.fromEntries(sorted),
    );
  }

  /// 불러올 때 읽지 못해 옮겨 둔 파일 설명. 다음 [load] 에서 비워진다.
  List<String> get loadErrors => List.unmodifiable(_loadErrors);
  final _loadErrors = <String>[];

  /// 파일이 없으면 빈 색인. 형식이 맞지 않는 파일은 `photos.json.corrupt-<시각>` 으로 옮기고
  /// [loadErrors] 에 남긴 뒤 빈 색인으로 시작한다.
  Future<void> load() async {
    _loadErrors.clear();
    final read = await readJsonFile(
      _file,
      _parse,
      now: _clock(),
      errors: _loadErrors,
    );
    _sources
      ..clear()
      ..addAll({
        for (final source in read?.sources ?? const <PhotoSource>[])
          source.id: source,
      });
    _photos.clear();
    _otherDevice.clear();
    _account
      ..clear()
      ..addAll(read?.account ?? const []);
    _removed
      ..clear()
      ..addAll(read?.removed ?? const []);
    _retired
      ..clear()
      ..addAll(read?.retired ?? const []);
    _dismissed
      ..clear()
      ..addAll(read?.dismissed ?? const []);
    for (final photo in read?.photos ?? const <IndexedPhoto>[]) {
      if (photo.fromOtherDevice) {
        _otherDevice.add(photo);
      } else {
        (_photos[photo.sourceId] ??= []).add(photo);
      }
    }
    notifyListeners();
  }

  static ({
    List<PhotoSource> sources,
    List<IndexedPhoto> photos,
    List<AccountSource> account,
    List<PhotoSource> removed,
    List<String> retired,
    List<String> dismissed,
  })
  _parse(Object? json) {
    if (json case {
      'sources': final List<dynamic> sources,
      'photos': final List<dynamic> photos,
    }) {
      return (
        sources: sources.map(PhotoSource.fromJson).toList(),
        photos: photos.map(IndexedPhoto.fromJson).toList(),
        account: switch (json['account']) {
          final List<dynamic> rows => rows.map(AccountSource.fromJson).toList(),
          _ => const [],
        },
        removed: switch (json['removedSources']) {
          final List<dynamic> rows => rows.map(PhotoSource.fromJson).toList(),
          _ => const [],
        },
        retired: _strings(json['retiredAccountIds']),
        dismissed: _strings(json['dismissedDrive']),
      );
    }
    throw FormatException('사진 색인 파일 형식 오류', json);
  }

  static List<String> _strings(Object? json) => switch (json) {
    final List<dynamic> list => list.whereType<String>().toList(),
    _ => const [],
  };

  /// Adds or changes a source. A Drive folder added by hand is offered and
  /// kept in the account again.
  Future<void> saveSource(PhotoSource source) async {
    _sources[source.id] = source;
    if (AccountSource.driveIdOf(source) case final id?) _dismissed.remove(id);
    await _write();
  }

  /// Drops a source and its photos; the photo files are not touched. The
  /// account record goes at the next sync (only once the account has been
  /// synced, so a device without sync keeps no list). A Drive folder is not
  /// offered or added again on this device.
  Future<void> removeSource(String sourceId) async {
    final source = _sources.remove(sourceId);
    if (source != null) {
      if (_account.isNotEmpty) {
        _removed.add(source);
        if (_removed.length > _removedCap) {
          _removed.removeRange(0, _removed.length - _removedCap);
        }
      }
      if (AccountSource.driveIdOf(source) case final id?) _dismissed.add(id);
    }
    _photos.remove(sourceId);
    await _write();
  }

  /// The account record [id] was replaced here (its folder connected again):
  /// it is hidden now and taken off at the next sync.
  Future<void> retireAccountRecord(String id) async {
    if (!_retired.add(id)) return;
    await _write();
  }

  /// The account's folders after a sync.
  Future<void> replaceAccountSources(List<AccountSource> rows) async {
    _account
      ..clear()
      ..addAll(rows);
    await _write();
  }

  /// The account no longer has [sources] or the [retired] records (they
  /// were taken off).
  Future<void> forgetRemoved(
    Iterable<PhotoSource> sources, {
    Iterable<String> retired = const [],
  }) async {
    final ids = {for (final s in sources) s.id};
    _removed.removeWhere((s) => ids.contains(s.id));
    _retired.removeAll(retired);
    await _write();
  }

  /// 다른 기기에서 받은 사진을 [photos] 로 바꾼다.
  Future<void> replaceOtherDevice(List<IndexedPhoto> photos) async {
    _otherDevice
      ..clear()
      ..addAll(photos);
    await _write();
  }

  /// 출처의 항목을 [photos] 로 바꾸고 출처의 색인 시각을 남긴다.
  Future<void> replacePhotos(String sourceId, List<IndexedPhoto> photos) async {
    final source = _sources[sourceId];
    if (source == null) return;
    _sources[sourceId] = source.copyWith(indexedAt: _clock().toUtc());
    _photos[sourceId] = List.of(photos);
    await _write();
  }

  Future<void> _write() async {
    await _writes.run(
      () => writeJsonAtomically(_file, {
        'sources': [for (final s in _sources.values) s.toJson()],
        // 화면용 [photos] 가 아니라 출처별 항목 전체를 저장한다.
        'photos': [
          for (final list in _photos.values)
            for (final p in list) p.toJson(),
          for (final p in _otherDevice) p.toJson(),
        ],
        if (_account.isNotEmpty)
          'account': [for (final a in _account) a.toJson()],
        if (_removed.isNotEmpty)
          'removedSources': [for (final s in _removed) s.toJson()],
        if (_retired.isNotEmpty) 'retiredAccountIds': [..._retired],
        if (_dismissed.isNotEmpty) 'dismissedDrive': [..._dismissed],
      }),
    );
    notifyListeners();
  }
}
