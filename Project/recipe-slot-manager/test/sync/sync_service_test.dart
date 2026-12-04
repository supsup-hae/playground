import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/place_log_store.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/sync/photo_sync.dart';
import 'package:recipe_slot_manager/sync/remote_library.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';

import 'photo_sync_test.dart' show FakeRemotePhotos;

/// id 별 body 를 들고 있는 가짜 원격 보관함. 올린 행은 그대로 저장한다.
class FakeRemote implements RemoteLibrary {
  final recipeRows = <String, Object?>{};
  final loadoutRows = <String, Object?>{};
  final uploadedRecipes = <List<String>>[];
  final uploadedLoadouts = <List<String>>[];
  final versionRows = <String, Object?>{};
  final uploadedVersions = <List<String>>[];

  /// Thrown by both fetching and upserting.
  Object? failure;

  /// Thrown by upserting only, after the fetch succeeded.
  Exception? upsertFailure;
  Exception? versionFailure;

  @override
  Future<List<Object?>> fetchVersions() async {
    if (versionFailure case final error?) throw error;
    return versionRows.values.toList();
  }

  @override
  Future<void> upsertVersions(List<RecipeVersion> versions) async {
    if (versionFailure case final error?) throw error;
    uploadedVersions.add([for (final v in versions) v.key]);
    for (final v in versions) {
      versionRows[v.key] = v.toJson();
    }
  }

  @override
  Future<RemoteChanges> fetchAll() async {
    if (failure case final error?) throw error;
    return RemoteChanges(
      recipes: recipeRows.values.toList(),
      loadouts: loadoutRows.values.toList(),
    );
  }

  @override
  Future<void> upsert({
    required List<Recipe> recipes,
    required List<Loadout> loadouts,
  }) async {
    if (failure ?? upsertFailure case final error?) throw error;
    uploadedRecipes.add([for (final r in recipes) r.id]);
    uploadedLoadouts.add([for (final l in loadouts) l.id]);
    for (final r in recipes) {
      recipeRows[r.id] = r.toJson();
    }
    for (final l in loadouts) {
      loadoutRows[l.id] = l.toJson();
    }
  }
}

final idA = 'a' * 32;
final idB = 'b' * 32;

void main() {
  late Directory root;
  late DateTime now;
  late FakeRemote remote;

  LibraryStore newLibrary(String name) =>
      LibraryStore(Directory(p.join(root.path, name)), clock: () => now);

  SyncService newService(
    LibraryStore library, {
    CameraLog? log,
    PhotoSync? photos,
  }) => SyncService(
    library: library,
    remote: remote,
    log: log ?? CameraLog(),
    stateFile: File(p.join(library.directory.path, 'sync.json')),
    clock: () => now,
    photos: photos,
  );

  Recipe recipe(String id, String name) => Recipe(
    id: id,
    name: name,
    values: const {'highlight': 1},
    updatedAt: DateTime.utc(2000),
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('sync_service_test');
    now = DateTime.utc(2026, 10, 17, 9);
    remote = FakeRemote();
  });

  tearDown(() => root.deleteSync(recursive: true));

  test('원격 행을 합치고, 원격에 없는 기기 행을 올리고, 시각을 남긴다', () async {
    final library = newLibrary('a');
    await library.load();
    await library.saveRecipe(recipe(idA, 'Local'));
    remote.recipeRows[idB] = recipe(idB, 'Remote').toJson();
    final service = newService(library);

    expect(await service.sync(), isTrue);

    expect(library.recipes.map((r) => r.name), ['Local', 'Remote']);
    expect(remote.uploadedRecipes.single, [idA]);
    expect(service.lastSyncAt, now);
    final reloaded = newService(library);
    await reloaded.loadState();
    expect(reloaded.lastSyncAt, now);
  });

  test('위치 올리기는 처음엔 꺼져 있고, 켜면 기억하고 바로 동기화한다', () async {
    final library = newLibrary('a');
    await library.load();
    final service = newService(library);
    await service.loadState();
    expect(service.shareLocation, isFalse);

    await service.setShareLocation(true);

    expect(service.shareLocation, isTrue);
    expect(service.lastSyncAt, now, reason: '켜자마자 동기화했다');
    final reloaded = newService(library);
    await reloaded.loadState();
    expect(reloaded.shareLocation, isTrue);
  });

  group('레시피 버전', () {
    test('기기의 버전을 올리고, 다른 기기의 버전을 받는다', () async {
      final deviceA = newLibrary('a');
      final deviceB = newLibrary('b');
      await deviceA.load();
      await deviceB.load();
      await deviceA.saveRecipe(recipe(idA, 'v1'));
      now = now.add(const Duration(minutes: 1));
      await deviceA.saveRecipe(recipe(idA, 'v2'));

      await newService(deviceA).sync();
      await newService(deviceB).sync();

      expect(remote.uploadedVersions.first, hasLength(2));
      expect(deviceB.versionsOf(idA).map((v) => v.name), ['v1', 'v2']);

      await newService(deviceA).sync();
      expect(
        remote.uploadedVersions.last,
        isEmpty,
        reason: '이미 올린 버전은 다시 올리지 않는다',
      );
    });

    test('버전 동기화가 실패해도 보관함 동기화는 성공한다', () async {
      final library = newLibrary('a');
      await library.load();
      await library.saveRecipe(recipe(idA, 'Local'));
      remote.versionFailure = Exception('recipe_versions 없음');
      final log = CameraLog();

      expect(await newService(library, log: log).sync(), isTrue);

      expect(remote.recipeRows, contains(idA));
      expect(log.entries.map((e) => e.$2), contains(contains('버전 동기화 실패')));
    });

    test('읽지 못하는 원격 버전은 건너뛴다', () async {
      final library = newLibrary('a');
      await library.load();
      remote.versionRows['broken'] = {'recipeId': idA};

      expect(await newService(library).sync(), isTrue);
      expect(library.versionsOf(idA), isEmpty);
    });

    test('필드 표에 없거나 범위 밖 값의 원격 버전은 그 행만 건너뛴다', () async {
      final library = newLibrary('a');
      await library.load();
      Map<String, Object?> row(int minute, Map<String, Object?> values) => {
        'recipeId': idA,
        'savedAt': DateTime.utc(2026, 1, 1, 0, minute).toIso8601String(),
        'name': 'v$minute',
        'values': values,
      };
      remote.versionRows
        ..['ok'] = row(1, {'highlight': 1})
        ..['unknown'] = row(2, {'bogus': 1})
        ..['range'] = row(3, {'highlight': 99});

      expect(await newService(library).sync(), isTrue);
      expect(library.versionsOf(idA).map((v) => v.name), ['v1']);
    });
  });

  test('오프라인에서 먼저 고친 기기가 늦게 동기화해도 다른 기기의 더 최근 수정을 덮어쓰지 않는다', () async {
    final deviceA = newLibrary('a');
    final deviceB = newLibrary('b');
    await deviceA.load();
    await deviceB.load();
    await deviceA.saveRecipe(recipe(idA, 'Original'));
    await newService(deviceA).sync();
    await newService(deviceB).sync();

    now = DateTime.utc(2026, 10, 17, 10);
    await deviceA.saveRecipe(
      deviceA.recipes.single.copyWith(name: 'A 10시', updatedAt: now),
    );
    now = DateTime.utc(2026, 10, 17, 11);
    await deviceB.saveRecipe(
      deviceB.recipes.single.copyWith(name: 'B 11시', updatedAt: now),
    );
    await newService(deviceB).sync();

    now = DateTime.utc(2026, 10, 17, 12);
    await newService(deviceA).sync();

    expect(deviceA.recipes.single.name, 'B 11시');
    expect(Recipe.fromJson(remote.recipeRows[idA]).name, 'B 11시');
  });

  test('다른 기기 시계가 늦어도, 마지막 동기화 시각보다 이른 원격 행을 받는다', () async {
    final library = newLibrary('a');
    await library.load();
    final service = newService(library);
    await service.sync();

    remote.recipeRows[idB] = recipe(idB, '시계가 늦은 기기').toJson();
    now = now.add(const Duration(hours: 1));
    await service.sync();

    expect(library.recipes.single.name, '시계가 늦은 기기');
  });

  test('형식이 맞지 않는 원격 행은 건너뛰고, 그 id 의 기기 행으로 덮어쓰지도 않는다', () async {
    final library = newLibrary('a');
    await library.load();
    await library.saveRecipe(recipe(idA, 'Local'));
    final broken = {'id': idA, 'name': 'newer app', 'values': 'unknown'};
    remote.recipeRows[idA] = broken;
    remote.recipeRows[idB] = recipe(idB, 'Remote').toJson();
    remote.loadoutRows['x'] = {'slots': <Object?>[]};
    final log = CameraLog();

    expect(await newService(library, log: log).sync(), isTrue);

    expect(library.recipes.map((r) => r.name), ['Local', 'Remote']);
    expect(remote.recipeRows[idA], broken);
    expect(
      log.entries.map((e) => e.$2).firstWhere((m) => m.startsWith('동기화:')),
      contains('건너뜀 2'),
    );
  });

  test('원격에 닿지 못하면 기기 데이터와 동기화 시각은 그대로 두고 로그에 남긴다', () async {
    final library = newLibrary('a');
    await library.load();
    await library.saveRecipe(recipe(idA, 'Local'));
    remote.failure = const SocketException('offline');
    final log = CameraLog();
    final service = newService(library, log: log);

    expect(await service.sync(), isFalse);

    expect(library.recipes.single.name, 'Local');
    expect(service.lastSyncAt, isNull);
    expect(log.entries.last.$2, startsWith('동기화 실패'));
  });

  group('세트', () {
    Loadout loadout(String name) => Loadout(
      id: 'l1',
      name: name,
      slots: [idA, null, null, null, null, null, null],
      updatedAt: DateTime.utc(2000),
    );

    test('두 기기에서 같은 세트를 고치면 늦게 고친 쪽만 남고 그것만 올라간다', () async {
      final deviceA = newLibrary('a');
      final deviceB = newLibrary('b');
      await deviceA.load();
      await deviceB.load();
      await deviceA.saveLoadout(loadout('Original'));
      await newService(deviceA).sync();
      await newService(deviceB).sync();

      now = DateTime.utc(2026, 10, 17, 10);
      await deviceA.saveLoadout(
        deviceA.loadouts.single.copyWith(name: 'A 10시', updatedAt: now),
      );
      now = DateTime.utc(2026, 10, 17, 11);
      await deviceB.saveLoadout(
        deviceB.loadouts.single.copyWith(name: 'B 11시', updatedAt: now),
      );
      await newService(deviceB).sync();
      expect(remote.uploadedLoadouts.last, ['l1']);

      now = DateTime.utc(2026, 10, 17, 12);
      await newService(deviceA).sync();

      expect(remote.uploadedLoadouts.last, isEmpty);
      expect(deviceA.loadouts.single.name, 'B 11시');
      expect(Loadout.fromJson(remote.loadoutRows['l1']).name, 'B 11시');
    });

    test('다른 기기에서 지운 세트는 이 기기에서도 지워지고 다시 올리지 않는다', () async {
      final deviceA = newLibrary('a');
      final deviceB = newLibrary('b');
      await deviceA.load();
      await deviceB.load();
      await deviceA.saveLoadout(loadout('Original'));
      await newService(deviceA).sync();
      await newService(deviceB).sync();

      now = DateTime.utc(2026, 10, 17, 10);
      await deviceB.deleteLoadout('l1');
      await newService(deviceB).sync();
      now = DateTime.utc(2026, 10, 17, 11);
      await newService(deviceA).sync();

      expect(deviceA.loadouts, isEmpty);
      expect(deviceA.allLoadouts.single.isDeleted, isTrue);
      expect(remote.uploadedLoadouts.last, isEmpty);
      expect(Loadout.fromJson(remote.loadoutRows['l1']).isDeleted, isTrue);
    });
  });

  test('받기는 되고 올리기만 실패하면 false, 동기화 시각은 그대로, 다음 동기화에 같은 행을 다시 올린다', () async {
    final library = newLibrary('a');
    await library.load();
    final service = newService(library);
    await service.sync();
    final firstSyncAt = now;

    now = now.add(const Duration(hours: 1));
    await library.saveRecipe(recipe(idA, 'Local'));
    remote.upsertFailure = const SocketException('upload cut off');
    final uploadsBefore = remote.uploadedRecipes.length;

    expect(await service.sync(), isFalse);

    expect(remote.uploadedRecipes, hasLength(uploadsBefore));
    expect(service.lastSyncAt, firstSyncAt);
    final reloaded = newService(library);
    await reloaded.loadState();
    expect(reloaded.lastSyncAt, firstSyncAt);

    remote.upsertFailure = null;
    now = now.add(const Duration(hours: 1));
    expect(await service.sync(), isTrue);

    expect(remote.uploadedRecipes.last, [idA]);
    expect(service.lastSyncAt, now);
  });

  test('updatedAt 이 같고 내용이 다르면 기기 행을 남기고 올리지도 않아 기기와 원격이 다르게 남는다', () async {
    final library = newLibrary('a');
    await library.load();
    await library.saveRecipe(recipe(idA, 'Local'));
    remote.recipeRows[idA] = recipe(
      idA,
      'Remote',
    ).copyWith(updatedAt: library.recipes.single.updatedAt).toJson();

    expect(await newService(library).sync(), isTrue);

    expect(library.recipes.single.name, 'Local');
    expect(remote.uploadedRecipes.last, isEmpty);
    expect(Recipe.fromJson(remote.recipeRows[idA]).name, 'Remote');
  });

  test('Exception 이 아닌 Error 가 나면 그대로 던지지만 동기화 중 표시는 풀린다', () async {
    final library = newLibrary('a');
    await library.load();
    final service = newService(library);
    remote.failure = StateError('bug');

    await expectLater(service.sync(), throwsStateError);

    expect(service.syncing, isFalse);
    remote.failure = null;
    expect(await service.sync(), isTrue);
  });

  group('사진 동기화', () {
    PhotoSync photoSync(RemotePhotosForTest remote, CameraLog log) => PhotoSync(
      photos: PhotoIndexStore(Directory(p.join(root.path, 'photos'))),
      logs: PlaceLogStore(Directory(p.join(root.path, 'photos'))),
      remote: remote,
      log: log,
    );

    test('보관함 다음에 사진과 기록도 맞춘다', () async {
      final library = newLibrary('a');
      await library.load();
      final log = CameraLog();

      expect(
        await newService(
          library,
          log: log,
          photos: photoSync(RemotePhotosForTest(), log),
        ).sync(),
        isTrue,
      );

      expect(log.entries.map((e) => e.$2), [
        startsWith('동기화:'),
        startsWith('버전 동기화:'),
        startsWith('사진 동기화:'),
      ]);
    });

    test('사진 동기화가 실패해도 보관함 동기화는 성공으로 남는다', () async {
      final library = newLibrary('a');
      await library.load();
      final log = CameraLog();
      final service = newService(
        library,
        log: log,
        photos: photoSync(
          RemotePhotosForTest()..failure = Exception('photos 테이블 없음'),
          log,
        ),
      );

      expect(await service.sync(), isTrue);

      expect(service.lastSyncAt, now);
      expect(log.entries.last.$2, startsWith('사진 동기화 실패'));
    });
  });

  test('서버 행 수 상한 오류는 무엇이 몇 개까지인지 쉬운 말로 바꾼다', () {
    expect(
      describeSyncFailure(
        Exception(
          'PostgrestException(message: row_limit recipes: 2000, code: P0001)',
        ),
      ),
      '서버에 저장할 수 있는 레시피 최대 개수(2000개)를 초과했습니다',
    );
    expect(
      describeSyncFailure(Exception('row_limit photos: 50000')),
      '서버에 저장할 수 있는 사진 색인 최대 개수(50000개)를 초과했습니다',
    );
    expect(describeSyncFailure(Exception('offline')), 'Exception: offline');
  });
}

class RemotePhotosForTest extends FakeRemotePhotos {
  Exception? failure;

  @override
  Future<List<Object?>> fetchPhotos() async {
    if (failure case final error?) throw error;
    return super.fetchPhotos();
  }
}
