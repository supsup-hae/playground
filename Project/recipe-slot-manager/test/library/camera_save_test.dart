import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/camera_save.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';

import '../support/test_app.dart';

void main() {
  late TestApp app;
  late List<SlotSnapshot> camera;

  setUp(() async {
    app = TestApp();
    await app.session.connect();
    camera = await app.session.camera.readAllSlots();
  });
  tearDown(() => app.dispose());

  Map<String, double> valuesOf(SlotSnapshot slot) =>
      acceptedValues(decodeSlot(slot));

  SlotSnapshot renamed(SlotSnapshot slot, String name) =>
      SlotSnapshot(slot: slot.slot, name: name, props: slot.props);

  test('처음 저장하면 슬롯마다 새 레시피, 다시 저장하면 그대로 둔다(버전도 늘지 않음)', () async {
    final first = await saveSlotsAsRecipes(app.library, camera);
    expect(first.map((s) => s.kind), everyElement(LibrarySaveKind.created));
    final count = app.library.recipes.length;
    final versions = {
      for (final r in app.library.recipes) r.id: app.library.versionsOf(r.id),
    };

    final again = await saveSlotsAsRecipes(app.library, camera);

    expect(again.map((s) => s.kind), everyElement(LibrarySaveKind.kept));
    expect(app.library.recipes, hasLength(count));
    for (final r in app.library.recipes) {
      expect(app.library.versionsOf(r.id), hasLength(versions[r.id]!.length));
    }
    expect(slotSaveSummary(again), '변경 없음 ${again.length}개');
  });

  test('값이 같으면 이름이 달라도 보관함 레시피를 쓰고 이름은 그대로', () async {
    final kept = await app.library.saveRecipe(
      Recipe(
        id: 'mine',
        name: 'Night Street',
        values: valuesOf(camera[0]),
        updatedAt: DateTime.utc(2026),
      ),
    );

    final saves = await saveSlotsAsRecipes(app.library, [camera[0]]);

    expect(saves.single.kind, LibrarySaveKind.kept);
    expect(saves.single.recipe.id, kept.id);
    expect(app.library.recipeById('mine')!.name, 'Night Street');
  });

  test('이름이 같고 값이 다르면 그 레시피의 새 버전이 되고, 예전 값도 버전으로 남는다', () async {
    final other = {...valuesOf(camera[0]), 'highlight': 2.0};
    await app.library.saveRecipe(
      Recipe(
        id: 'same-name',
        name: camera[0].name,
        values: acceptedValues(other),
        updatedAt: DateTime.utc(2026),
      ),
    );
    expect(app.library.versionsOf('same-name'), hasLength(1));

    final saves = await saveSlotsAsRecipes(app.library, [camera[0]]);

    expect(saves.single.kind, LibrarySaveKind.versioned);
    final versions = app.library.versionsOf('same-name');
    expect(versions, hasLength(2));
    expect(versions.first.values['highlight'], 2);
    expect(
      sameRecipeValues(
        app.library.recipeById('same-name')!.values,
        valuesOf(camera[0]),
      ),
      isTrue,
    );
  });

  test('한 번에 저장하는 두 슬롯이 이름만 같고 값이 다르면 둘 다 남는다', () async {
    final twin = renamed(camera[1], camera[0].name);

    final saves = await saveSlotsAsRecipes(app.library, [camera[0], twin]);

    expect(saves.map((s) => s.kind), [
      LibrarySaveKind.created,
      LibrarySaveKind.created,
    ]);
    expect(saves[0].recipe.id, isNot(saves[1].recipe.id));
    expect(
      app.library.recipes.where((r) => r.name == camera[0].name),
      hasLength(2),
    );
  });

  test('슬롯 이름 앞뒤 공백은 빼고 저장한다', () async {
    final spaced = renamed(camera[0], '  ${camera[0].name}  ');

    final saves = await saveSlotsAsRecipes(app.library, [spaced]);

    expect(saves.single.recipe.name, camera[0].name);
  });

  test('앱이 아는 값이 없는 슬롯은 건너뛴다', () async {
    final blank = SlotSnapshot(slot: 3, name: 'X', props: <int, Uint8List>{});

    expect(await saveSlotsAsRecipes(app.library, [blank]), isEmpty);
  });
}
