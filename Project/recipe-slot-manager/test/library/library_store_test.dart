import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/library/loadout.dart';
import 'package:recipe_slot_manager/library/recipe_history.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';

void main() {
  late Directory root;
  late DateTime now;

  LibraryStore newStore() => LibraryStore(root, clock: () => now);

  Recipe recipe(String id, String name, {DateTime? at}) => Recipe(
    id: id,
    name: name,
    values: const {'highlight': 1},
    updatedAt: at ?? DateTime.utc(2026),
  );

  setUp(() {
    root = Directory.systemTemp.createTempSync('library_store_test');
    now = DateTime.utc(2026, 10, 17, 9);
  });

  tearDown(() => root.deleteSync(recursive: true));

  group('Loadout', () {
    test('JSON 왕복 변환된다', () {
      final loadout = Loadout(
        id: 'l1',
        name: '야간 거리',
        slots: const ['r1', null, null, 'r2', null, null, null],
        updatedAt: now,
      );

      expect(Loadout.fromJson(loadout.toJson()).toJson(), loadout.toJson());
    });

    test('슬롯이 7칸이 아니면 FormatException', () {
      final json = {
        'id': 'l1',
        'name': 'x',
        'slots': [null, null],
        'updatedAt': now.toIso8601String(),
        'deletedAt': null,
      };
      expect(() => Loadout.fromJson(json), throwsFormatException);
    });

    test('슬롯에 문자열·null 이 아닌 값이 있으면 FormatException', () {
      final json = {
        'id': 'l1',
        'name': 'x',
        'slots': [1, null, null, null, null, null, null],
        'updatedAt': now.toIso8601String(),
        'deletedAt': null,
      };
      expect(() => Loadout.fromJson(json), throwsFormatException);
    });
  });

  test('저장한 레시피·세트를 새 저장소에서 그대로 불러오고, 저장 시각을 찍는다', () async {
    final store = newStore();
    await store.load();
    await store.saveRecipe(recipe('r1', 'Kodak'));
    await store.saveLoadout(
      Loadout(
        id: 'l1',
        name: '여행',
        slots: const ['r1', null, null, null, null, null, null],
        updatedAt: DateTime.utc(2000),
      ),
    );

    final reloaded = newStore();
    await reloaded.load();

    expect(reloaded.recipes.single.name, 'Kodak');
    expect(reloaded.recipes.single.updatedAt, now);
    expect(reloaded.loadouts.single.slots.first, 'r1');
    expect(reloaded.loadouts.single.updatedAt, now);
  });

  test('레시피는 이름순이고, 삭제한 것은 목록에서 빠지지만 동기화용으로 남는다', () async {
    final store = newStore();
    await store.load();
    await store.saveRecipe(recipe('r2', 'Velvia'));
    await store.saveRecipe(recipe('r1', 'Acros'));
    await store.deleteRecipe('r2');

    expect(store.recipes.map((r) => r.name), ['Acros']);
    expect(store.allRecipes.firstWhere((r) => r.id == 'r2').deletedAt, now);
  });

  test('지운 레시피·세트를 되살리면 목록에 돌아오고, 동기화로 전해지게 시각을 새로 찍는다', () async {
    final store = newStore();
    await store.saveRecipe(recipe('r1', 'Kodak'));
    await store.saveLoadout(
      Loadout(
        id: 'l1',
        name: '여행',
        slots: const ['r1', null, null, null, null, null, null],
        updatedAt: now,
      ),
    );
    await store.deleteRecipe('r1');
    await store.deleteLoadout('l1');
    now = now.add(const Duration(seconds: 3));

    await store.restoreRecipe('r1');
    await store.restoreLoadout('l1');

    expect(store.recipes.single.deletedAt, isNull);
    expect(store.recipes.single.updatedAt, now);
    expect(store.loadouts.single.name, '여행');
    final reloaded = newStore();
    await reloaded.load();
    expect(reloaded.recipes.single.name, 'Kodak');
  });

  test('시계가 움직이지 않아도 되살린 시각은 지운 시각보다 늦다', () async {
    final store = newStore();
    await store.saveRecipe(recipe('r1', 'Kodak'));
    await store.deleteRecipe('r1');
    final deleted = store.allRecipes.single.updatedAt;

    await store.restoreRecipe('r1');

    expect(store.recipes.single.updatedAt.isAfter(deleted), isTrue);
  });

  test('세트가 삭제된 레시피를 가리키면 그 칸은 비어 있다', () async {
    final store = newStore();
    await store.load();
    await store.saveRecipe(recipe('r1', 'Kodak'));
    final loadout = Loadout(
      id: 'l1',
      name: '여행',
      slots: const ['r1', 'missing', null, null, null, null, null],
      updatedAt: now,
    );
    await store.deleteRecipe('r1');

    expect(store.slotRecipes(loadout), everyElement(isNull));
  });

  test('저장하면 듣는 쪽에 알린다', () async {
    final store = newStore();
    await store.load();
    var notified = 0;
    store.addListener(() => notified++);

    await store.saveRecipe(recipe('r1', 'Kodak'));

    expect(notified, 1);
  });

  test('깨진 파일은 덮어쓰지 않고 옮겨 두며, 다른 파일은 그대로 읽는다', () async {
    final first = newStore();
    await first.load();
    await first.saveLoadout(
      Loadout(
        id: 'l1',
        name: '여행',
        slots: const [null, null, null, null, null, null, null],
        updatedAt: now,
      ),
    );
    File(p.join(root.path, 'recipes.json')).writeAsStringSync('{"recipes": 1}');

    final store = newStore();
    await store.load();
    await store.saveRecipe(recipe('r1', 'New'));

    expect(store.loadErrors.single, contains('recipes.json'));
    expect(store.loadouts.single.name, '여행');
    final quarantined = root
        .listSync()
        .map((e) => p.basename(e.path))
        .where((n) => n.startsWith('recipes.json.corrupt-'));
    expect(quarantined, hasLength(1));
    final kept = File(p.join(root.path, quarantined.single)).readAsStringSync();
    expect(kept, '{"recipes": 1}');
  });

  test('같은 파일에 동시에 저장해도 둘 다 끝나고 파일은 마지막 상태다', () async {
    final store = newStore();
    await store.load();

    await Future.wait([
      store.saveRecipe(recipe('r1', 'One')),
      store.saveRecipe(recipe('r2', 'Two')),
    ]);

    final reloaded = newStore();
    await reloaded.load();
    expect(reloaded.recipes.map((r) => r.name), ['One', 'Two']);
  });

  group('레시피 버전', () {
    Recipe valued(double highlight, {String name = 'Night'}) => Recipe(
      id: 'r1',
      name: name,
      values: {'highlight': highlight},
      updatedAt: now,
    );

    test('저장할 때마다 버전이 붙고, 새 저장소에서도 그대로 읽는다', () async {
      final store = newStore();
      await store.saveRecipe(valued(1));
      now = now.add(const Duration(minutes: 5));
      await store.saveRecipe(valued(-0.5));

      final reloaded = newStore();
      await reloaded.load();
      final versions = reloaded.versionsOf('r1');

      expect(versions.map((v) => v.values['highlight']), [1, -0.5]);
      expect(versions.last.savedAt, now);
      expect(versions.first.name, 'Night');
      expect(reloaded.versionsOf('없음'), isEmpty);
    });

    test('마지막 버전과 같은 이름·값을 다시 저장하면 버전을 늘리지 않는다', () async {
      final store = newStore();
      await store.saveRecipe(valued(1));
      await store.saveRecipe(valued(1));
      await store.saveRecipe(valued(1, name: 'Night 2'));

      expect(store.versionsOf('r1'), hasLength(2));
    });

    test('레시피마다 최근 20개만 남긴다', () async {
      final store = newStore();
      for (var i = 0; i < 22; i++) {
        await store.saveRecipe(valued(i.toDouble()));
      }

      final versions = store.versionsOf('r1');
      expect(versions, hasLength(LibraryStore.maxVersions));
      expect(versions.first.values['highlight'], 2);
    });

    test('동기화로 합친 레시피는 버전을 남기지 않는다', () async {
      final store = newStore();
      await store.mergeRemote(recipes: [valued(1)], loadouts: const []);

      expect(store.versionsOf('r1'), isEmpty);
    });

    test('원격 버전을 합치면 같은 버전은 한 번만, 시각 순서로, 최근 20개만 남긴다', () async {
      final store = newStore();
      await store.saveRecipe(valued(1));
      final local = store.versionsOf('r1').single;
      RecipeVersion at(int minutes) => RecipeVersion(
        recipeId: 'r1',
        savedAt: now.subtract(Duration(minutes: minutes)),
        name: 'Night',
        values: {'highlight': minutes.toDouble()},
      );

      final added = await store.mergeRemoteVersions([
        local,
        at(5),
        for (var i = 10; i < 40; i++) at(i),
      ]);

      final versions = store.versionsOf('r1');
      expect(added, LibraryStore.maxVersions - 1);
      expect(versions, hasLength(LibraryStore.maxVersions));
      expect(versions.last.savedAt, now);
      expect(versions[versions.length - 2].values['highlight'], 5);
      final reloaded = newStore();
      await reloaded.load();
      expect(reloaded.versionsOf('r1'), hasLength(LibraryStore.maxVersions));
    });

    test('깨진 버전 파일은 옮겨 두고 레시피는 그대로 읽는다', () async {
      await newStore().saveRecipe(valued(1));
      File(p.join(root.path, 'recipe_history.json')).writeAsStringSync('{');

      final store = newStore();
      await store.load();

      expect(store.recipes.single.name, 'Night');
      expect(store.versionsOf('r1'), isEmpty);
      expect(store.loadErrors, isNotEmpty);
    });
  });

  group('mergeRemote', () {
    test('id 별로 updatedAt 이 늦은 쪽을 남기고, 원격 삭제도 반영한다', () async {
      final store = newStore();
      await store.load();
      now = DateTime.utc(2026, 10, 17, 10);
      await store.saveRecipe(recipe('local-newer', 'Local'));
      now = DateTime.utc(2026, 10, 17, 8);
      await store.saveRecipe(recipe('remote-newer', 'Old'));
      await store.saveRecipe(recipe('deleted-remotely', 'Gone'));

      final changed = await store.mergeRemote(
        recipes: [
          recipe('local-newer', 'Remote', at: DateTime.utc(2026, 10, 17, 9)),
          recipe('remote-newer', 'New', at: DateTime.utc(2026, 10, 17, 9)),
          recipe(
            'deleted-remotely',
            'Gone',
            at: DateTime.utc(2026, 10, 17, 9),
          ).markDeleted(DateTime.utc(2026, 10, 17, 9)),
          recipe('brand-new', 'Fresh', at: DateTime.utc(2026, 10, 17, 9)),
        ],
        loadouts: const [],
      );

      expect(changed, 3);
      expect(store.recipes.map((r) => r.name), ['Fresh', 'Local', 'New']);
      final reloaded = newStore();
      await reloaded.load();
      expect(reloaded.recipes.map((r) => r.name), ['Fresh', 'Local', 'New']);
    });

    Loadout loadout(String id, String name, DateTime at) => Loadout(
      id: id,
      name: name,
      slots: const [null, null, null, null, null, null, null],
      updatedAt: at,
    );

    test('세트도 id 별로 updatedAt 이 늦은 쪽을 남기고, 원격 삭제도 반영한다', () async {
      final store = newStore();
      await store.load();
      now = DateTime.utc(2026, 10, 17, 10);
      await store.saveLoadout(loadout('local-newer', 'Local', now));
      now = DateTime.utc(2026, 10, 17, 8);
      await store.saveLoadout(loadout('remote-newer', 'Old', now));
      await store.saveLoadout(loadout('deleted-remotely', 'Gone', now));
      final at = DateTime.utc(2026, 10, 17, 9);

      final changed = await store.mergeRemote(
        recipes: const [],
        loadouts: [
          loadout('local-newer', 'Remote', at),
          loadout('remote-newer', 'New', at),
          loadout('deleted-remotely', 'Gone', at).markDeleted(at),
          loadout('brand-new', 'Fresh', at),
        ],
      );

      expect(changed, 3);
      expect(store.loadouts.map((l) => l.name), ['Fresh', 'Local', 'New']);
      final reloaded = newStore();
      await reloaded.load();
      expect(reloaded.loadouts.map((l) => l.name), ['Fresh', 'Local', 'New']);
    });

    test('updatedAt 이 같으면 내용이 달라도 기기 행을 남긴다', () async {
      final store = newStore();
      await store.load();
      await store.saveRecipe(recipe('r1', 'Local'));
      await store.saveLoadout(loadout('l1', 'Local', now));

      final changed = await store.mergeRemote(
        recipes: [recipe('r1', 'Remote', at: now)],
        loadouts: [loadout('l1', 'Remote', now)],
      );

      expect(changed, 0);
      expect(store.recipes.single.name, 'Local');
      expect(store.loadouts.single.name, 'Local');
    });
  });
}
