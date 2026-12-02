import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/drive_reader.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/recipe/recipe.dart';

/// A Drive folder from the account as a source this device reads over the
/// Drive API, or null when it cannot be found in Drive.
Future<PhotoSource?> driveSourceOf(AccountSource row, DriveClient drive) async {
  final path = row.drivePath;
  if (path == null) return null;
  final id = row.driveFolderId ?? await drive.findPath(path);
  if (id == null) return null;
  return PhotoSource(
    id: newRecipeId(),
    kind: PhotoSourceKind.drive,
    name: row.name,
    location: id,
    shownPath: path,
  );
}

/// Adds the account's Drive folders this device does not read yet, when
/// Drive is already allowed (no consent is asked here). Returns how many
/// were added.
Future<int> mirrorDriveSources(
  PhotoIndexStore store,
  DeviceIdentity device,
  DriveClient drive,
) async {
  final rows = groupAccountSources(
    store.accountSources,
    store.sources,
    device,
  ).reconnect.where((r) => r.isDrive).toList();
  if (rows.isEmpty || !await drive.allowed) return 0;
  var added = 0;
  for (final row in rows) {
    final source = await driveSourceOf(row, drive);
    if (source == null) continue;
    if (store.sources.any(
      (s) => s.kind == PhotoSourceKind.drive && s.location == source.location,
    )) {
      continue;
    }
    await store.saveSource(source);
    added++;
  }
  return added;
}
