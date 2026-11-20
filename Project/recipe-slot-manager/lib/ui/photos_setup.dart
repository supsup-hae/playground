import 'package:flutter/widgets.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/photo_indexer.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place_log_store.dart';
import 'package:recipe_slot_manager/photo/place_store.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';

/// Dependencies and state for the Photos tab, retained by [AppShell] across tab
/// switches.
///
/// - [addSource]: platform-specific folder picker (macOS directory picker or Android system folder picker)
/// - [allowLocation]: re-requests photo location permission on Android
/// - [filter]: active query filter; loadout save logs ([logs]) apply only year, region, and search text
/// - [mapTiles]: enables OpenStreetMap tiles (disabled in tests)
typedef PhotosSetup = ({
  PhotoIndexStore store,
  PhotoIndexer indexer,
  PlaceStore places,
  PlaceLogStore logs,
  PhotoThumbnails thumbnails,
  ValueNotifier<PhotoFilter> filter,
  Future<PhotoSource?> Function(BuildContext context) addSource,
  Future<void> Function()? allowLocation,
  bool mapTiles,
});
