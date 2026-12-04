import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place_log.dart';
import 'package:recipe_slot_manager/photo/place_log_store.dart';
import 'package:recipe_slot_manager/sync/photo_sync.dart';
import 'package:recipe_slot_manager/sync/remote_photos.dart';

/// 키·id 별 body 를 들고 있는 가짜 원격. 올린 행은 그대로 저장한다.
class FakeRemotePhotos implements RemotePhotos {
  final photoRows = <String, Object?>{};
  final logRows = <String, Object?>{};
  final uploadedPhotos = <String>[];
  final uploadedLogs = <String>[];

  @override
  Future<List<Object?>> fetchPhotos() async => photoRows.values.toList();

  @override
  Future<void> upsertPhotos(List<RemotePhoto> photos) async {
    for (final photo in photos) {
      uploadedPhotos.add(photo.key);
      photoRows[photo.key] = photo.toJson();
    }
  }

  @override
  Future<List<Object?>> fetchLogs() async => logRows.values.toList();

  @override
  Future<void> upsertLogs(List<PlaceLog> logs) async {
    for (final log in logs) {
      uploadedLogs.add(log.id);
      logRows[log.id] = log.toJson();
    }
  }

  final sourceRows = <String, Object?>{};
  final deletedSources = <String>[];

  /// Set to make the photo folder table look missing.
  Exception? sourcesError;

  @override
  Future<List<Object?>> fetchSources() async {
    if (sourcesError case final e?) throw e;
    return sourceRows.values.toList();
  }

  @override
  Future<void> upsertSources(List<AccountSource> sources) async {
    for (final s in sources) {
      sourceRows[s.id] = s.toJson();
    }
  }

  @override
  Future<void> deleteSources(List<String> ids) async {
    if (sourcesError case final e?) throw e;
    deletedSources.addAll(ids);
    ids.forEach(sourceRows.remove);
  }
}

void main() {
  late Directory root;
  late PhotoIndexStore photos;
  late PlaceLogStore logs;
  late FakeRemotePhotos remote;
  late CameraLog log;
  late PhotoSync sync;
  final shot = DateTime.utc(2026, 10, 11, 15, 26, 10);
  const tokyo = (latitude: 35.6587, longitude: 139.7005);
  // [tokyo] as shared: rounded to about 100 m.
  const tokyoShared = (latitude: 35.659, longitude: 139.701);

  IndexedPhoto local(String name, {GeoPoint? location, DateTime? shotAt}) =>
      IndexedPhoto(
        sourceId: 's1',
        file: (id: '/m/$name', name: name, size: 100, modifiedMs: 1),
        info: PhotoInfo(
          shotAt: shotAt ?? shot,
          utcOffset: const Duration(hours: 9),
          location: location,
          model: 'X-T5',
          recipe: const {'filmSimulation': 16},
        ),
      );

  String keyOf(String name) =>
      '${name.toLowerCase()}|${shot.toIso8601String()}';

  PlaceLog placeLog(String id) => PlaceLog(
    id: id * 32,
    loggedAt: DateTime.utc(2026, 10, 20),
    utcOffset: Duration.zero,
    loadoutId: 'l1',
    loadoutName: '세트',
    slots: List.filled(7, null),
  );

  Future<void> putLocal(List<IndexedPhoto> list) async {
    await photos.saveSource(
      const PhotoSource(
        id: 's1',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        location: '/m',
      ),
    );
    await photos.replacePhotos('s1', list);
  }

  setUp(() {
    root = Directory.systemTemp.createTempSync('photo_sync_test');
    photos = PhotoIndexStore(Directory('${root.path}/photos'));
    logs = PlaceLogStore(Directory('${root.path}/photos'));
    remote = FakeRemotePhotos();
    log = CameraLog();
    sync = PhotoSync(photos: photos, logs: logs, remote: remote, log: log);
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('이 기기 사진을 올리고, 다른 기기 사진을 받아 함께 보인다', () async {
    await putLocal([local('DSCF0001.JPG')]);
    remote.photoRows[keyOf('DSCF0002.JPG')] = RemotePhoto(
      key: keyOf('DSCF0002.JPG'),
      name: 'DSCF0002.JPG',
      info: PhotoInfo(shotAt: shot, location: tokyoShared),
    ).toJson();

    await sync.sync(shareLocation: true);

    expect(remote.uploadedPhotos, [keyOf('DSCF0001.JPG')]);
    final read = RemotePhoto.fromJson(remote.photoRows[keyOf('DSCF0001.JPG')]);
    expect(read.info.model, 'X-T5');
    expect(read.info.recipe, {'filmSimulation': 16});
    expect(photos.photos.map((p) => p.file.name).toSet(), {
      'DSCF0001.JPG',
      'DSCF0002.JPG',
    });
    expect(photos.otherDevicePhotos.single.info?.location, tokyoShared);
  });

  test('올리는 사진 행에는 파일 경로·바이트 없이 키·파일 이름·촬영 정보만 있다', () async {
    await putLocal([local('DSCF0001.JPG')]);

    await sync.sync();

    final row = remote.photoRows[keyOf('DSCF0001.JPG')] as Map<String, Object?>;
    expect(row.keys, unorderedEquals(['key', 'name', 'info']));
    expect(row['name'], 'DSCF0001.JPG');
    expect((row['info'] as Map<String, Object?>).keys.toSet(), {
      'shotAt',
      'utcOffsetMinutes',
      'model',
      'recipe',
    });
    expect(jsonEncode(row), isNot(contains('/m/')));
  });

  test('원격에 같은 사진이 있으면 다시 올리지 않고, 위치가 새로 생겼을 때만 올린다', () async {
    await putLocal([local('DSCF0001.JPG')]);
    await sync.sync();
    remote.uploadedPhotos.clear();

    await sync.sync();
    expect(remote.uploadedPhotos, isEmpty);

    await photos.replacePhotos('s1', [local('DSCF0001.JPG', location: tokyo)]);
    await sync.sync(shareLocation: true);
    expect(remote.uploadedPhotos, [keyOf('DSCF0001.JPG')]);
    final read = RemotePhoto.fromJson(remote.photoRows[keyOf('DSCF0001.JPG')]);
    expect(read.info.location, tokyoShared, reason: '약 100m 로 반올림해 올린다');
  });

  test('위치 올리기가 꺼져 있으면 위치 없이 올리고, 이미 올라간 위치도 지운다', () async {
    await putLocal([local('DSCF0001.JPG', location: tokyo)]);
    remote.photoRows[keyOf('DSCF0002.JPG')] = RemotePhoto(
      key: keyOf('DSCF0002.JPG'),
      name: 'DSCF0002.JPG',
      info: PhotoInfo(shotAt: shot, location: tokyo),
    ).toJson();
    final logged = PlaceLog(
      id: 'd' * 32,
      loggedAt: DateTime.utc(2026, 10, 20),
      utcOffset: Duration.zero,
      location: tokyo,
      accuracy: 12,
      loadoutId: 'l1',
      loadoutName: '세트',
      slots: List.filled(7, null),
    );
    remote.logRows[logged.id] = logged.toJson();

    await sync.sync();

    for (final row in remote.photoRows.values) {
      expect(RemotePhoto.fromJson(row).info.location, isNull);
    }
    final up = PlaceLog.fromJson(remote.logRows[logged.id]);
    expect(up.location, isNull);
    expect(up.accuracy, isNull);
    expect(
      photos.localPhotos.single.info?.location,
      tokyo,
      reason: '이 기기의 색인은 그대로',
    );
  });

  test('이 기기 사본에 위치가 없으면 원격의 위치를 지우지 않는다', () async {
    remote.photoRows[keyOf('DSCF0001.JPG')] = RemotePhoto(
      key: keyOf('DSCF0001.JPG'),
      name: 'DSCF0001.JPG',
      info: PhotoInfo(shotAt: shot, location: tokyo),
    ).toJson();
    await putLocal([local('DSCF0001.JPG')]);

    await sync.sync(shareLocation: true);

    expect(remote.uploadedPhotos, [keyOf('DSCF0001.JPG')]);
    final read = RemotePhoto.fromJson(remote.photoRows[keyOf('DSCF0001.JPG')]);
    expect(read.info.location, tokyoShared, reason: '다른 기기가 찾은 위치는 남는다');
  });

  test('촬영 시각이 없거나 읽지 못한 사진은 올리지 않는다', () async {
    await putLocal([
      IndexedPhoto(
        sourceId: 's1',
        file: (id: 'a', name: 'a.jpg', size: 1, modifiedMs: 1),
        info: const PhotoInfo(),
      ),
      const IndexedPhoto(
        sourceId: 's1',
        file: (id: 'b', name: 'b.jpg', size: 1, modifiedMs: 1),
        error: '깨짐',
      ),
    ]);

    await sync.sync();

    expect(remote.uploadedPhotos, isEmpty);
  });

  test('형식이 틀린 원격 행은 건너뛰고 로그에 센다', () async {
    remote.photoRows['x'] = {'key': 'x'};

    await sync.sync();

    expect(photos.otherDevicePhotos, isEmpty);
    expect(log.entries.last.$2, contains('건너뜀 1'));
  });

  test('기록: 없는 id 만 받고, 원격에 없는 이 기기 기록만 올린다', () async {
    await logs.add(placeLog('a'));
    await logs.add(placeLog('b'));
    remote.logRows['b' * 32] = placeLog('b').toJson();
    remote.logRows['c' * 32] = placeLog('c').toJson();

    await sync.sync();

    expect(remote.uploadedLogs, ['a' * 32]);
    expect(logs.logs.map((l) => l.id).toSet(), {'a' * 32, 'b' * 32, 'c' * 32});
    expect(
      log.entries.last.$2,
      '사진 동기화: 사진 다운로드 0, 업로드 0, 기록 다운로드 1, 업로드 1, 건너뜀 0, 위치 업로드 안 함',
    );
  });

  group('사진 폴더 목록(계정)', () {
    const mac = DeviceIdentity(id: 'm1', name: 'MacBook', platform: 'macos');
    const drivePath =
        '/Users/me/Library/CloudStorage/GoogleDrive-me@example.com/My Drive/사진/Fujifilm';

    setUp(() {
      sync = PhotoSync(
        photos: photos,
        logs: logs,
        remote: remote,
        log: log,
        device: mac,
        home: '/Users/me',
      );
    });

    test('이 기기 폴더는 ~ 경로로, 드라이브 폴더는 드라이브 안 경로로 올린다', () async {
      await photos.saveSource(
        const PhotoSource(
          id: 'a',
          kind: PhotoSourceKind.folder,
          name: 'X-T5',
          location: '/Users/me/Pictures/X-T5',
          bookmark: 'secret-bookmark',
        ),
      );
      await photos.saveSource(
        const PhotoSource(
          id: 'b',
          kind: PhotoSourceKind.folder,
          name: 'Fujifilm',
          location: drivePath,
        ),
      );

      await sync.sync();

      final device = remote.sourceRows['dev:m1:a']! as Map<String, Object?>;
      expect(device['path'], '~/Pictures/X-T5');
      expect(device.toString(), isNot(contains('secret-bookmark')));
      final drive =
          remote.sourceRows['drive:사진/fujifilm']! as Map<String, Object?>;
      expect(drive['drivePath'], '사진/Fujifilm');
      expect(drive['kind'], 'drive');
      expect(photos.accountSources, hasLength(2));
    });

    test('목록에서 뺀 폴더는 계정에서도 지운다', () async {
      await photos.saveSource(
        const PhotoSource(
          id: 'a',
          kind: PhotoSourceKind.folder,
          name: 'X-T5',
          location: '/Users/me/Pictures/X-T5',
        ),
      );
      await sync.sync();
      await photos.removeSource('a');
      await sync.sync();

      expect(remote.deletedSources, ['dev:m1:a']);
      expect(remote.sourceRows, isEmpty);
      expect(photos.removedSources, isEmpty);
    });

    test('다른 기기가 찾은 드라이브 폴더 id 는 남긴다', () async {
      remote.sourceRows['drive:사진/fujifilm'] = const AccountSource(
        id: 'drive:사진/fujifilm',
        kind: PhotoSourceKind.drive,
        name: 'Fujifilm',
        deviceId: 'p1',
        deviceName: 'Android 휴대폰',
        platform: 'android',
        drivePath: '사진/Fujifilm',
        driveFolderId: 'F123',
      ).toJson();
      await photos.saveSource(
        const PhotoSource(
          id: 'b',
          kind: PhotoSourceKind.folder,
          name: 'Fujifilm',
          location: drivePath,
        ),
      );

      await sync.sync();

      final row = remote.sourceRows['drive:사진/fujifilm']! as Map;
      expect(row['driveFolderId'], 'F123');
      expect(row['deviceId'], 'm1');
    });

    test('폴더 표가 없어도 사진 동기화는 끝나고 로그에 남긴다', () async {
      remote.sourcesError = Exception(
        'relation "photo_sources" does not exist',
      );
      await putLocal([local('DSCF0001.JPG')]);

      await sync.sync();

      expect(remote.uploadedPhotos, hasLength(1));
      expect(log.entries.last.$2, contains('사진 폴더 동기화 실패'));
    });

    test('나누기: 드라이브와 다시 설치 전 이 기기 폴더는 다시 연결, 나머지는 다른 기기', () {
      const reinstalled = DeviceIdentity(
        id: 'm2',
        name: 'MacBook',
        platform: 'macos',
      );
      AccountSource row(String id, String device, {String? drive}) =>
          AccountSource(
            id: id,
            kind: drive == null
                ? PhotoSourceKind.folder
                : PhotoSourceKind.drive,
            name: id,
            deviceId: device,
            deviceName: device == 'p1' ? 'Android 휴대폰' : 'MacBook',
            platform: device == 'p1' ? 'android' : 'macos',
            drivePath: drive,
          );
      final groups = groupAccountSources(
        [
          row('drive:a', 'p1', drive: 'a'),
          row('dev:m1:x', 'm1'),
          row('dev:p1:y', 'p1'),
        ],
        const [],
        reinstalled,
      );
      expect([for (final r in groups.reconnect) r.id], ['drive:a', 'dev:m1:x']);
      expect([for (final r in groups.otherDevices) r.id], ['dev:p1:y']);
    });

    test('휴대폰은 이름이 모두 같으므로 다른 휴대폰 폴더는 다른 기기로 본다', () {
      const phoneB = DeviceIdentity(
        id: 'p2',
        name: 'Android 휴대폰',
        platform: 'android',
      );
      expect(phoneB.hasOwnName, isFalse);
      final groups = groupAccountSources(
        const [
          AccountSource(
            id: 'dev:p1:y',
            kind: PhotoSourceKind.mediaFolder,
            name: 'Camera',
            deviceId: 'p1',
            deviceName: 'Android 휴대폰',
            platform: 'android',
          ),
        ],
        const [],
        phoneB,
      );
      expect(groups.reconnect, isEmpty);
      expect([for (final r in groups.otherDevices) r.id], ['dev:p1:y']);
    });

    test('다시 연결로 바뀐 예전 기록은 계정에서 지운다', () async {
      remote.sourceRows['dev:old:x'] = const AccountSource(
        id: 'dev:old:x',
        kind: PhotoSourceKind.folder,
        name: 'X-T5',
        deviceId: 'old',
        deviceName: 'MacBook',
        platform: 'macos',
        path: '~/Pictures/X-T5',
      ).toJson();
      await sync.sync();
      expect(photos.accountSources, hasLength(1));

      await photos.retireAccountRecord('dev:old:x');
      await sync.sync();

      expect(remote.deletedSources, contains('dev:old:x'));
      expect(remote.sourceRows.containsKey('dev:old:x'), isFalse);
      expect(photos.retiredAccountIds, isEmpty);
    });

    test('드라이브 경로: 이름 속 / 는 이스케이프해 같은 이름으로 돌아온다', () {
      const names = ['2024/10', '50%', '사진'];
      final path = DrivePath.join(names);
      expect(path, '2024%2F10/50%25/사진');
      expect(DrivePath.split(path), names);
      expect(
        AccountSource.drivePathOf(
          const PhotoSource(
            id: 'm',
            kind: PhotoSourceKind.folder,
            name: 'x',
            location: '/Users/me/Library/CloudStorage/GoogleDrive-me@example.com/My Drive/a%b/c',
          ),
        ),
        'a%25b/c',
      );
    });
  });
}
