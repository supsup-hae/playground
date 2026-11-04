import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/recipe/recipe_diff.dart';

/// 세트의 C1–C7 레시피([recipes], 비운 슬롯은 null)가 [camera] 에 그대로 들어 있는지.
/// 레시피가 하나도 없거나 카메라를 읽지 않았으면 false.
bool loadoutOnCamera(List<Recipe?> recipes, List<SlotSnapshot>? camera) {
  if (camera == null || recipes.every((r) => r == null)) return false;
  final bySlot = {for (final s in camera) s.slot: s};
  for (var i = 0; i < recipes.length; i++) {
    final recipe = recipes[i];
    if (recipe == null) continue;
    final slot = bySlot[i + 1];
    if (slot == null || !recipeInSlot(recipe, slot)) return false;
  }
  return true;
}

/// Whether [slot] holds [recipe]: same name and no value differs.
bool recipeInSlot(Recipe recipe, SlotSnapshot slot) =>
    slot.name == recipe.name &&
    diffValues(decodeSlot(slot), recipe.values).isEmpty;
