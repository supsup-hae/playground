import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/library/loadout_camera.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';

import '../support/test_app.dart';

Recipe _recipe(SlotSnapshot from, {String? name, Map<String, double>? over}) =>
    Recipe(
      id: 'r${from.slot}',
      name: name ?? from.name,
      values: {...decodeSlot(from), ...?over},
      updatedAt: DateTime.utc(2026),
    );

void main() {
  late TestApp app;
  late List<SlotSnapshot> camera;

  setUp(() async {
    app = TestApp();
    await app.session.connect();
    camera = await app.session.camera.readAllSlots();
  });
  tearDown(() => app.dispose());

  test('레시피가 든 슬롯이 모두 카메라와 같으면 카메라에 든 세트다', () {
    final recipes = <Recipe?>[
      _recipe(camera[0]),
      null,
      _recipe(camera[2]),
      null,
      null,
      null,
      null,
    ];

    expect(loadoutOnCamera(recipes, camera), isTrue);
  });

  test('값이 하나라도 다르면 아니다', () {
    final changed = [
      _recipe(camera[0], over: {'highlight': 1.5}),
      ...List.filled(6, null),
    ];

    expect(loadoutOnCamera(changed, camera), isFalse);
  });

  test('값을 모두 같게 정한 레시피는 이름이 달라도 그 슬롯에 든 것으로 본다', () {
    final renamed = [
      _recipe(camera[0], name: 'Other'),
      ...List.filled(6, null),
    ];

    expect(loadoutOnCamera(renamed, camera), isTrue);
  });

  test('값을 몇 개만 정한 레시피는 이름까지 같아야 한다(앞뒤 공백은 빼고)', () {
    final film = decodeSlot(camera[0])['filmSimulation']!;
    Recipe partial(String name) => Recipe(
      id: 'p',
      name: name,
      values: {'filmSimulation': film},
      updatedAt: DateTime.utc(2026),
    );

    expect(recipeInSlot(partial('Other'), camera[0]), isFalse);
    expect(recipeInSlot(partial(' ${camera[0].name} '), camera[0]), isTrue);
  });

  test('names 를 주면 슬롯 이름까지 같아야 카메라에 그대로 든 것', () {
    final renamed = [
      _recipe(camera[0], name: 'Other'),
      ...List.filled(6, null),
    ];

    expect(loadoutOnCamera(renamed, camera, names: true), isFalse);
    expect(
      loadoutOnCamera(
        [_recipe(camera[0]), ...List.filled(6, null)],
        camera,
        names: true,
      ),
      isTrue,
    );
  });

  test('빈 세트이거나 카메라를 읽지 않았으면 아니다', () {
    expect(loadoutOnCamera(List.filled(7, null), camera), isFalse);
    expect(
      loadoutOnCamera([_recipe(camera[0]), ...List.filled(6, null)], null),
      isFalse,
    );
  });
}
