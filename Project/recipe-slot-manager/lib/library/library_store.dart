import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';
import 'package:recipe_slot_manager/util/serial_queue.dart';

/// 레시피와 세트를 기기의 JSON 파일(`recipes.json`, `loadouts.json`)에 저장한다.
///
/// 삭제는 삭제 시각만 기록하고 행은 남겨, 동기화 때 다른 기기에도 삭제가 전해지게 한다.
class LibraryStore extends ChangeNotifier {
  LibraryStore(this.directory, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Directory directory;
  final DateTime Function() _clock;
  final _recipes = <String, Recipe>{};
  final _loadouts = <String, Loadout>{};

  /// Versions per recipe id, oldest first. Only saves made on this device.
  final _versions = <String, List<RecipeVersion>>{};

  /// How many versions to keep per recipe.
  static const maxVersions = 20;

  /// 파일 쓰기를 하나씩 한다. 저장이 겹치면 늦게 시작한 쓰기가 먼저 끝나 앞의 내용으로
  /// 덮일 수 있으므로, 쓰는 시점의 최신 상태를 순서대로 쓴다.
  final _writes = SerialQueue();

  File get _recipeFile => File(p.join(directory.path, 'recipes.json'));
  File get _loadoutFile => File(p.join(directory.path, 'loadouts.json'));
  File get _historyFile => File(p.join(directory.path, 'recipe_history.json'));

  /// The recipe's versions, oldest first. Empty when there are none.
  List<RecipeVersion> versionsOf(String recipeId) =>
      List.unmodifiable(_versions[recipeId] ?? const <RecipeVersion>[]);

  /// The recipe's saved values, newest first: what photos shot with it may
  /// hold ([PastValues]).
  Iterable<Map<String, double>> pastValuesOf(Recipe recipe) =>
      (_versions[recipe.id] ?? const <RecipeVersion>[]).reversed.map(
        (v) => v.values,
      );

  /// A live recipe that sets the same values as [values]
  /// ([sameRecipeValues]): the one named [name] if there is one, else the
  /// first by name. Null when none does.
  Recipe? recipeWithValues(Map<String, double> values, {String? name}) {
    final same = [
      for (final recipe in recipes)
        if (sameRecipeValues(recipe.values, values)) recipe,
    ];
    return same.where((r) => r.name == name).firstOrNull ?? same.firstOrNull;
  }

  /// 삭제하지 않은 레시피, 이름순.
  List<Recipe> get recipes =>
      _recipes.values.where((r) => !r.isDeleted).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  /// 삭제하지 않은 세트, 이름순.
  List<Loadout> get loadouts =>
      _loadouts.values.where((l) => !l.isDeleted).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  /// 삭제 표시를 포함한 전체. 동기화가 쓴다.
  Iterable<Recipe> get allRecipes => _recipes.values;
  Iterable<Loadout> get allLoadouts => _loadouts.values;

  Recipe? recipeById(String? id) => switch (_recipes[id]) {
    final recipe? when !recipe.isDeleted => recipe,
    _ => null,
  };

  /// 세트의 슬롯 1–7 에 해당하는 레시피. 비운 칸, 없거나 삭제된 레시피는 null.
  List<Recipe?> slotRecipes(Loadout loadout) => [
    for (final id in loadout.slots) recipeById(id),
  ];

  /// 불러올 때 읽지 못해 옮겨 둔 파일 설명. 다음 [load] 에서 비워진다.
  List<String> get loadErrors => List.unmodifiable(_loadErrors);
  final _loadErrors = <String>[];

  /// 파일이 없으면 빈 보관함. 형식이 맞지 않는 파일은 덮어쓰지 않도록
  /// `<이름>.corrupt-<시각>` 으로 옮기고 [loadErrors] 에 남긴 뒤, 그 파일은 비어 있는 것으로 본다.
  Future<void> load() async {
    _loadErrors.clear();
    final recipes = await _read(_recipeFile, 'recipes', Recipe.fromJson);
    final loadouts = await _read(_loadoutFile, 'loadouts', Loadout.fromJson);
    final versions = await _read(
      _historyFile,
      'versions',
      RecipeVersion.fromJson,
    );
    _versions.clear();
    for (final v in versions) {
      (_versions[v.recipeId] ??= []).add(v);
    }
    _recipes
      ..clear()
      ..addAll({for (final r in recipes) r.id: r});
    _loadouts
      ..clear()
      ..addAll({for (final l in loadouts) l.id: l});
    notifyListeners();
  }

  Future<Recipe> saveRecipe(Recipe recipe) async {
    final stamped = recipe.copyWith(updatedAt: _clock().toUtc());
    _recipes[stamped.id] = stamped;
    final added = _addVersion(stamped);
    await _writeRecipes();
    if (added) await _writeFile(_historyFile, _historyJson);
    return stamped;
  }

  /// Appends a version unless name and values equal the last one, then trims
  /// to [maxVersions]. Returns whether a version was added.
  bool _addVersion(Recipe recipe) {
    final list = _versions[recipe.id] ??= [];
    if (list.isNotEmpty &&
        list.last.name == recipe.name &&
        mapEquals(list.last.values, recipe.values)) {
      return false;
    }
    list.add(
      RecipeVersion(
        recipeId: recipe.id,
        savedAt: recipe.updatedAt,
        name: recipe.name,
        values: recipe.values,
      ),
    );
    if (list.length > maxVersions) {
      list.removeRange(0, list.length - maxVersions);
    }
    return true;
  }

  /// Adds remote versions this device does not have, keeps each recipe's
  /// versions in save order and trims to [maxVersions]. Returns how many new
  /// versions were kept.
  Future<int> mergeRemoteVersions(List<RecipeVersion> remote) async {
    final known = {for (final v in allVersions) v.key};
    final added = <String>{};
    for (final v in remote) {
      if (!known.add(v.key)) continue;
      (_versions[v.recipeId] ??= []).add(v);
      added.add(v.key);
    }
    if (added.isEmpty) return 0;
    for (final id in {for (final v in remote) v.recipeId}) {
      final list = _versions[id]!
        ..sort((a, b) => a.savedAt.compareTo(b.savedAt));
      if (list.length > maxVersions) {
        list.removeRange(0, list.length - maxVersions);
      }
    }
    await _writeFile(_historyFile, _historyJson);
    notifyListeners();
    return allVersions.where((v) => added.contains(v.key)).length;
  }

  /// Every version on this device. Sync uploads the ones the remote lacks.
  Iterable<RecipeVersion> get allVersions => _versions.values.expand((l) => l);

  Future<void> deleteRecipe(String id) async {
    final recipe = _recipes[id];
    if (recipe == null) return;
    _recipes[id] = recipe.markDeleted(_clock().toUtc());
    await _writeRecipes();
  }

  /// Now, but always later than [deleted], so an undo wins over the delete
  /// on sync even with a coarse clock.
  DateTime _after(DateTime deleted) {
    final now = _clock().toUtc();
    return now.isAfter(deleted)
        ? now
        : deleted.add(const Duration(milliseconds: 1));
  }

  /// Brings back a recipe deleted with [deleteRecipe].
  Future<void> restoreRecipe(String id) async {
    final recipe = _recipes[id];
    if (recipe == null || !recipe.isDeleted) return;
    _recipes[id] = recipe.markRestored(_after(recipe.updatedAt));
    await _writeRecipes();
  }

  /// Brings back a loadout deleted with [deleteLoadout].
  Future<void> restoreLoadout(String id) async {
    final loadout = _loadouts[id];
    if (loadout == null || !loadout.isDeleted) return;
    _loadouts[id] = loadout.markRestored(_after(loadout.updatedAt));
    await _writeLoadouts();
  }

  Future<Loadout> saveLoadout(Loadout loadout) async {
    final stamped = loadout.copyWith(updatedAt: _clock().toUtc());
    _loadouts[stamped.id] = stamped;
    await _writeLoadouts();
    return stamped;
  }

  Future<void> deleteLoadout(String id) async {
    final loadout = _loadouts[id];
    if (loadout == null) return;
    _loadouts[id] = loadout.markDeleted(_clock().toUtc());
    await _writeLoadouts();
  }

  /// 원격 행을 합친다. id 별로 updatedAt 이 늦은 쪽을 남기고, 바뀐 행 수를 돌려준다.
  /// 원격 행의 시각은 그대로 둔다.
  Future<int> mergeRemote({
    required List<Recipe> recipes,
    required List<Loadout> loadouts,
  }) async {
    var changed = 0;
    for (final remote in recipes) {
      final local = _recipes[remote.id];
      if (local == null || remote.updatedAt.isAfter(local.updatedAt)) {
        _recipes[remote.id] = remote;
        changed++;
      }
    }
    for (final remote in loadouts) {
      final local = _loadouts[remote.id];
      if (local == null || remote.updatedAt.isAfter(local.updatedAt)) {
        _loadouts[remote.id] = remote;
        changed++;
      }
    }
    if (changed > 0) {
      await _writeFile(_recipeFile, _recipeJson);
      await _writeFile(_loadoutFile, _loadoutJson);
      notifyListeners();
    }
    return changed;
  }

  Future<void> _writeRecipes() async {
    await _writeFile(_recipeFile, _recipeJson);
    notifyListeners();
  }

  Future<void> _writeLoadouts() async {
    await _writeFile(_loadoutFile, _loadoutJson);
    notifyListeners();
  }

  /// [json] 은 쓰기 차례가 왔을 때 만든다.
  Future<void> _writeFile(File file, Map<String, Object> Function() json) =>
      _writes.run(() => writeJsonAtomically(file, json()));

  Map<String, Object> _recipeJson() => {
    'recipes': [for (final r in _recipes.values) r.toJson()],
  };

  Map<String, Object> _historyJson() => {
    'versions': [
      for (final list in _versions.values)
        for (final v in list) v.toJson(),
    ],
  };

  Map<String, Object> _loadoutJson() => {
    'loadouts': [for (final l in _loadouts.values) l.toJson()],
  };

  Future<List<T>> _read<T>(
    File file,
    String key,
    T Function(Object?) parse,
  ) async =>
      await readJsonFile(
        file,
        (json) {
          if (json case final Map<String, dynamic> map) {
            if (map[key] case final List<dynamic> rows) {
              return [for (final row in rows) parse(row)];
            }
          }
          throw FormatException('$key 파일 형식 오류', file.path);
        },
        now: _clock(),
        errors: _loadErrors,
      ) ??
      [];
}
