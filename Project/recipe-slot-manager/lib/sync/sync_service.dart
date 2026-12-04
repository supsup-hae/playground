import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/sync/photo_sync.dart';
import 'package:recipe_slot_manager/sync/remote_library.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';

/// Synchronizes the local library with the remote library.
///
/// Fetches all remote rows, merges by keeping the row with the later
/// `updatedAt` per ID ([LibraryStore.mergeRemote]), and uploads local rows
/// that are missing or newer than their remote counterparts. Malformed remote
/// rows are skipped without being overwritten by local rows with the same ID.
/// When [photos] is provided, photo index entries and loadout logs are synced
/// afterward without affecting the library sync result.
/// Persists the last sync timestamp in [stateFile] as `{ "lastSyncAt": ISO 8601 UTC }`.
class SyncService extends ChangeNotifier {
  SyncService({
    required this.library,
    required this.remote,
    required this.log,
    required this.stateFile,
    this.photos,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LibraryStore library;
  final RemoteLibrary remote;
  final CameraLog log;
  final File stateFile;
  final PhotoSync? photos;
  final DateTime Function() _clock;

  DateTime? _lastSyncAt;
  var _syncing = false;

  DateTime? get lastSyncAt => _lastSyncAt;

  /// Whether photo and set-record locations go up (rounded to about
  /// 100 m). Off unless turned on on this device.
  bool get shareLocation => _shareLocation;
  var _shareLocation = false;

  /// Turns location sharing on or off and syncs, so rows already up follow
  /// the new choice (a location shared before is taken off when turned off).
  Future<void> setShareLocation(bool on) async {
    if (on == _shareLocation) return;
    _shareLocation = on;
    notifyListeners();
    await _writeState();
    await sync();
  }

  Future<void> _writeState() => writeJsonAtomically(stateFile, {
    'lastSyncAt': ?_lastSyncAt?.toIso8601String(),
    'shareLocation': _shareLocation,
  });
  bool get syncing => _syncing;

  /// 파일이 없거나 형식이 맞지 않으면 동기화한 적 없는 것으로 본다.
  Future<void> loadState() async {
    _lastSyncAt = null;
    _shareLocation = false;
    if (await stateFile.exists()) {
      try {
        final json = jsonDecode(await stateFile.readAsString());
        if (json case {'lastSyncAt': final String text}) {
          _lastSyncAt = parseUtc(text);
        }
        if (json case {'shareLocation': final bool on}) _shareLocation = on;
      } on FormatException {
        _lastSyncAt = null;
      }
    }
    notifyListeners();
  }

  /// 성공하면 true. 원격에 닿지 못하면 기기 데이터와 동기화 시각을 그대로 두고 false.
  Future<bool> sync() async {
    if (_syncing) return false;
    _syncing = true;
    notifyListeners();
    try {
      final startedAt = _clock().toUtc();
      final changes = await remote.fetchAll();
      final recipes = _parse(changes.recipes, Recipe.fromJson, (r) => r.id);
      final loadouts = _parse(changes.loadouts, Loadout.fromJson, (l) => l.id);
      final merged = await library.mergeRemote(
        recipes: recipes.rows,
        loadouts: loadouts.rows,
      );

      final upRecipes = [
        for (final r in library.allRecipes)
          if (recipes.isNewerLocally(r.id, r.updatedAt)) r,
      ];
      final upLoadouts = [
        for (final l in library.allLoadouts)
          if (loadouts.isNewerLocally(l.id, l.updatedAt)) l,
      ];
      await remote.upsert(recipes: upRecipes, loadouts: upLoadouts);

      _lastSyncAt = startedAt;
      await _writeState();
      log.add(
        '동기화: 다운로드 ${changes.recipes.length + changes.loadouts.length}, '
        '병합 $merged, 업로드 ${upRecipes.length + upLoadouts.length}, '
        '건너뜀 ${recipes.skipped + loadouts.skipped}',
      );
      await _syncVersions();
      await _syncPhotos();
      return true;
    } on Exception catch (e) {
      log.add('동기화 실패: ${describeSyncFailure(e)}');
      return false;
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  /// Versions sync after the library and never fail it: the table comes from
  /// a separate SQL file that may not be set up yet.
  Future<void> _syncVersions() async {
    try {
      final bodies = await remote.fetchVersions();
      final versions = <RecipeVersion>[];
      var skipped = 0;
      for (final body in bodies) {
        try {
          versions.add(RecipeVersion.fromJson(body));
        } on FormatException {
          skipped++;
        }
      }
      final merged = await library.mergeRemoteVersions(versions);
      final remoteKeys = {for (final v in versions) v.key};
      final up = [
        for (final v in library.allVersions)
          if (!remoteKeys.contains(v.key)) v,
      ];
      await remote.upsertVersions(up);
      log.add(
        '버전 동기화: 다운로드 ${bodies.length}, 병합 $merged, '
        '업로드 ${up.length}, 건너뜀 $skipped',
      );
    } on Exception catch (e) {
      log.add('버전 동기화 실패: ${describeSyncFailure(e)}');
    }
  }

  Future<void> _syncPhotos() async {
    try {
      await photos?.sync(shareLocation: _shareLocation);
    } on Exception catch (e) {
      log.add('사진 동기화 실패: ${describeSyncFailure(e)}');
    }
  }

  static _Parsed<T> _parse<T>(
    List<Object?> bodies,
    T Function(Object?) fromJson,
    String Function(T) idOf,
  ) {
    final parsed = _Parsed<T>();
    for (final body in bodies) {
      try {
        final row = fromJson(body);
        parsed.rows.add(row);
        parsed.remoteUpdatedAt[idOf(row)] = switch (body) {
          {'updatedAt': final String text} => parseUtc(text),
          _ => null,
        };
      } on FormatException {
        parsed.skipped++;
        if (body case {'id': final String id}) parsed.unreadable.add(id);
      }
    }
    return parsed;
  }
}

/// 원격 행을 읽은 결과.
class _Parsed<T> {
  final rows = <T>[];

  /// 읽은 원격 행의 id → updatedAt.
  final remoteUpdatedAt = <String, DateTime?>{};

  /// 형식을 읽지 못한 원격 행의 id. 기기 행으로 덮어쓰지 않는다.
  final unreadable = <String>{};
  var skipped = 0;

  /// 기기 행을 올려야 하는지: 원격에 없거나, 원격보다 늦게 고쳤을 때.
  bool isNewerLocally(String id, DateTime localUpdatedAt) {
    if (unreadable.contains(id)) return false;
    if (!remoteUpdatedAt.containsKey(id)) return true;
    final remote = remoteUpdatedAt[id];
    return remote == null || localUpdatedAt.isAfter(remote);
  }
}

/// What the server's per-account row cap (`supabase/row-limits.sql`, which
/// fails with `row_limit <table>: <max>`) means, in plain words. Any other
/// failure is given as it came.
String describeSyncFailure(Object error) {
  final text = '$error';
  final cap = RegExp(r'row_limit (\w+): (\d+)').firstMatch(text);
  if (cap == null) return text;
  final what = switch (cap[1]) {
    'recipes' => '레시피',
    'loadouts' => '세트',
    'recipe_versions' => '레시피 버전',
    'photos' => '사진 색인',
    'place_logs' => '세트 기록',
    'photo_sources' => '사진 폴더',
    final other => other,
  };
  return '서버에 저장할 수 있는 $what 최대 개수(${cap[2]}개)를 초과했습니다';
}
