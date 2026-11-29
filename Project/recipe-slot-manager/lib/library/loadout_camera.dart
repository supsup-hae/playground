import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';
import 'package:recipe_slot_manager/recipe/recipe_diff.dart';

/// Whether the set's C1–C7 recipes ([recipes], null for an empty slot) are
/// in [camera] ([recipeInSlot]). With [names], each slot must also carry the
/// recipe's name: writing the set would still rename a slot otherwise. False
/// with no recipe or when the camera was not read.
bool loadoutOnCamera(
  List<Recipe?> recipes,
  List<SlotSnapshot>? camera, {
  bool names = false,
}) {
  if (camera == null || recipes.every((r) => r == null)) return false;
  final bySlot = {for (final s in camera) s.slot: s};
  for (var i = 0; i < recipes.length; i++) {
    final recipe = recipes[i];
    if (recipe == null) continue;
    final slot = bySlot[i + 1];
    if (slot == null || !recipeInSlot(recipe, slot)) return false;
    if (names && slot.name.trim() != recipe.name.trim()) return false;
  }
  return true;
}

/// Whether [slot] holds [recipe]: no value the recipe sets differs, and the
/// name is the same (spaces around it aside) or the recipe sets exactly the
/// slot's values (a library recipe kept under another name, camera-library
/// plan). A recipe that sets only a few fields needs its name to match, or
/// it would be found in every slot with those few values.
bool recipeInSlot(Recipe recipe, SlotSnapshot slot) {
  final camera = decodeSlot(slot);
  if (diffValues(camera, recipe.values).isNotEmpty) return false;
  return slot.name.trim() == recipe.name.trim() ||
      sameRecipeValues(camera, recipe.values);
}
