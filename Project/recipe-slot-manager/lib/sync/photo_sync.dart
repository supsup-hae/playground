import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place_log.dart';
import 'package:recipe_slot_manager/photo/place_log_store.dart';
import 'package:recipe_slot_manager/sync/remote_photos.dart';

/// 사진 색인과 세트 저장 기록을 원격과 맞춘다. 원격 행은 지우지 않고 더하기만 한다.
///
/// - 사진: 원격 행을 모두 받아 "다른 기기" 사진으로 둔다. 원격에 없거나 위치가 지금 올릴 값과
///   다른 행만 올린다. 촬영 시각이 없는 사진은 올리지 않는다
/// - 기록: 없는 id 만 받고, 원격에 없거나 위치가 지금 올릴 값과 다른 기록만 올린다
/// - 위치는 [sync] 의 shareLocation 이 켜져 있을 때만 약 100m 로 반올림해 올린다
///
/// 원격에 닿지 못하면 예외를 그대로 던진다.
class PhotoSync {
  PhotoSync({
    required this.photos,
    required this.logs,
    required this.remote,
    required this.log,
  });

  final PhotoIndexStore photos;
  final PlaceLogStore logs;
  final RemotePhotos remote;
  final CameraLog log;

  /// [shareLocation] off: rows go up without a location, and rows already
  /// up with one are written again without it. On: locations go up rounded
  /// to [sharedLocation].
  Future<void> sync({bool shareLocation = false}) async {
    GeoPoint? shared(GeoPoint? point) =>
        shareLocation && point != null ? sharedLocation(point) : null;

    var skipped = 0;
    final remotePhotos = <String, RemotePhoto>{};
    for (final body in await remote.fetchPhotos()) {
      try {
        final photo = RemotePhoto.fromJson(body);
        remotePhotos[photo.key] = photo;
      } on FormatException {
        skipped++;
      }
    }
    await photos.replaceOtherDevice([
      for (final photo in remotePhotos.values)
        IndexedPhoto(
          sourceId: otherDeviceSourceId,
          file: (id: photo.key, name: photo.name, size: 0, modifiedMs: 0),
          info: photo.info,
        ),
    ]);

    // Every row should hold what this device shares now: new photos go up,
    // and rows whose location differs (more exact, or not shared) are
    // written again, other devices' rows included.
    final upPhotos = <RemotePhoto>[];
    final localKeys = <String>{};
    for (final photo in photos.localPhotos) {
      final key = PhotoIndexStore.photoKey(photo);
      final info = photo.info;
      if (key == null || info == null) continue;
      localKeys.add(key);
      final known = remotePhotos[key];
      // A copy here without a location keeps the one another device found.
      final want = info.withLocation(
        shared(info.location ?? known?.info.location),
      );
      if (known == null || known.info.location != want.location) {
        upPhotos.add(RemotePhoto(key: key, name: photo.file.name, info: want));
      }
    }
    for (final known in remotePhotos.values) {
      if (localKeys.contains(known.key)) continue;
      final location = known.info.location;
      if (location != shared(location)) {
        upPhotos.add(
          RemotePhoto(
            key: known.key,
            name: known.name,
            info: known.info.withLocation(shared(location)),
          ),
        );
      }
    }
    await remote.upsertPhotos(upPhotos);

    final remoteLogs = <String, PlaceLog>{};
    for (final body in await remote.fetchLogs()) {
      try {
        final log = PlaceLog.fromJson(body);
        remoteLogs[log.id] = log;
      } on FormatException {
        skipped++;
      }
    }
    final added = await logs.addAll(remoteLogs.values.toList());
    final upLogs = <PlaceLog>[];
    for (final log in logs.logs) {
      final location = shared(log.location);
      final want = log.withLocation(
        location,
        location == null ? null : log.accuracy,
      );
      final known = remoteLogs[log.id];
      if (known == null ||
          known.location != want.location ||
          known.accuracy != want.accuracy) {
        upLogs.add(want);
      }
    }
    await remote.upsertLogs(upLogs);

    log.add(
      '사진 동기화: 사진 받음 ${remotePhotos.length}, 올림 ${upPhotos.length}, '
      '기록 받음 $added, 올림 ${upLogs.length}, 건너뜀 $skipped, '
      '위치 ${shareLocation ? '올림(약 100m)' : '안 올림'}',
    );
  }
}

/// [point] rounded to three decimals (about 100 m), as it is shared.
GeoPoint sharedLocation(GeoPoint point) => (
  latitude: (point.latitude * 1000).round() / 1000,
  longitude: (point.longitude * 1000).round() / 1000,
);
