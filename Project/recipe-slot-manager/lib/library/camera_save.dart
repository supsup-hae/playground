import 'package:recipe_slot_manager/camera/slot_snapshot.dart';
import 'package:recipe_slot_manager/import/recipe_import.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';
import 'package:recipe_slot_manager/recipe/recipe_codec.dart';

/// What saving imported values to the library did.
enum LibrarySaveKind {
  /// A recipe with the same values was there; nothing new was saved.
  kept,

  /// A recipe with the same name got the values as a new version.
  versioned,

  /// A new recipe.
  created,
}

/// The library recipe that now holds the values, and how it got them.
typedef LibrarySave = ({Recipe recipe, LibrarySaveKind kind});

/// One camera slot's outcome.
typedef SlotSave = ({int slot, Recipe recipe, LibrarySaveKind kind});

/// Saves imported [values] named [name] without making copies
/// (camera-library plan):
/// - a recipe with the same values is used as it is, even under another name;
/// - else, with [versionByName], a recipe named [name] gets the values as a
///   new version (camera slots: a slot's name is the recipe it holds);
/// - else a new recipe is made. A photo's or a screenshot's name is a file
///   name, which says nothing about which recipe it is, so those are not
///   versioned by name.
///
/// Recipes in [used] (already taken by another slot of the same batch) are
/// not turned into a new version; the saved recipe's id is added to it.
Future<LibrarySave> saveToLibrary(
  LibraryStore library, {
  required String name,
  required Map<String, double> values,
  required ImportSource source,
  bool versionByName = false,
  Set<String>? used,
  DateTime Function() clock = DateTime.now,
}) async {
  final taken = used ?? <String>{};
  final accepted = acceptedValues(values);
  final fitted = fitPresetName(name.trim());
  if (library.recipeWithValues(accepted, name: fitted) case final same?) {
    taken.add(same.id);
    return (recipe: same, kind: LibrarySaveKind.kept);
  }
  final named = fitted.isEmpty || !versionByName
      ? null
      : library.recipes
            .where((r) => r.name == fitted && !taken.contains(r.id))
            .firstOrNull;
  if (named != null) {
    // A recipe from before versions were kept has no history: keep its
    // current values as a version first, so photos shot with them still
    // belong to it.
    if (library.versionsOf(named.id).isEmpty) await library.saveRecipe(named);
    final saved = await library.saveRecipe(
      named.copyWith(values: accepted, updatedAt: clock().toUtc()),
    );
    taken.add(saved.id);
    return (recipe: saved, kind: LibrarySaveKind.versioned);
  }
  final created = await library.saveRecipe(
    importedRecipe(name: fitted, values: accepted, source: source).recipe,
  );
  taken.add(created.id);
  return (recipe: created, kind: LibrarySaveKind.created);
}

/// Saves each slot of [slots] with [saveToLibrary]. Two slots with one name
/// and different values both stay: a recipe used by an earlier slot is not
/// turned into a new version. Slots with no value the app knows are skipped.
Future<List<SlotSave>> saveSlotsAsRecipes(
  LibraryStore library,
  List<SlotSnapshot> slots, {
  DateTime Function() clock = DateTime.now,
}) async {
  final results = <SlotSave>[];
  final used = <String>{};
  for (final slot in slots) {
    final values = acceptedValues(decodeSlot(slot));
    if (values.isEmpty) continue;
    final (:recipe, :kind) = await saveToLibrary(
      library,
      name: slot.name,
      values: values,
      source: ImportSource.cameraSlot,
      versionByName: true,
      used: used,
      clock: clock,
    );
    results.add((slot: slot.slot, recipe: recipe, kind: kind));
  }
  return results;
}

/// `새 레시피 2 · 새 버전 1 · 그대로 4`, parts with none left out.
String slotSaveSummary(List<SlotSave> saves) {
  int count(LibrarySaveKind kind) => saves.where((s) => s.kind == kind).length;
  return [
    if (count(LibrarySaveKind.created) case final n when n > 0) '새 레시피 $n개',
    if (count(LibrarySaveKind.versioned) case final n when n > 0) '새 버전 $n개',
    if (count(LibrarySaveKind.kept) case final n when n > 0) '변경 없음 $n개',
  ].join(' · ');
}
