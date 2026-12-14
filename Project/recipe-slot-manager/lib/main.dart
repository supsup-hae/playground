import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:recipe_slot_manager/ble/ble_link.dart';
import 'package:recipe_slot_manager/camera/android_ptp_transport.dart';
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/camera/camera_session.dart';
import 'package:recipe_slot_manager/camera/fuji_camera.dart';
import 'package:recipe_slot_manager/camera/macos_ptp_transport.dart';
import 'package:recipe_slot_manager/camera/ptp_channel.dart';
import 'package:recipe_slot_manager/camera/slot_backup_store.dart';
import 'package:recipe_slot_manager/design/app_theme.dart';
import 'package:recipe_slot_manager/design/dial_spin_loader.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/auto_index.dart';
import 'package:recipe_slot_manager/photo/drive_mirror.dart';
import 'package:recipe_slot_manager/photo/drive_reader.dart';
import 'package:recipe_slot_manager/photo/folder_reader.dart';
import 'package:recipe_slot_manager/photo/geocoder.dart';
import 'package:recipe_slot_manager/photo/locator.dart';
import 'package:recipe_slot_manager/photo/media_folder_reader.dart';
import 'package:recipe_slot_manager/photo/photo_index_store.dart';
import 'package:recipe_slot_manager/photo/photo_indexer.dart';
import 'package:recipe_slot_manager/photo/photo_query.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/photo/place_log_store.dart';
import 'package:recipe_slot_manager/photo/place_logger.dart';
import 'package:recipe_slot_manager/photo/place_resolver.dart';
import 'package:recipe_slot_manager/photo/place_store.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:recipe_slot_manager/sync/photo_sync.dart';
import 'package:recipe_slot_manager/sync/remote_library.dart';
import 'package:recipe_slot_manager/sync/remote_photos.dart';
import 'package:recipe_slot_manager/sync/supabase_config.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';
import 'package:recipe_slot_manager/ui/app_shell.dart';
import 'package:recipe_slot_manager/ui/boot_screen.dart';
import 'package:recipe_slot_manager/ui/drive_folder_sheet.dart';
import 'package:recipe_slot_manager/ui/photo_source_picker.dart';
import 'package:recipe_slot_manager/ui/photo_thumbnail.dart';
import 'package:recipe_slot_manager/ui/photos_setup.dart';
import 'package:recipe_slot_manager/ui/sync_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 앱이 끝날 때까지 유지하는 자동 색인 수명주기 리스너.
AppLifecycleListener? _autoIndexListener;

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Something to look at from the first frame; the stores load behind it.
  runApp(const BootScreen());
  try {
    await _start(binding);
  } on Object catch (e, stack) {
    // Without this a failed start leaves the dial standing for good
    // (recipe-v1.0.1 on Android). Show the error so it can be reported.
    FlutterError.reportError(
      FlutterErrorDetails(exception: e, stack: stack, library: 'startup'),
    );
    runApp(BootFailedScreen(error: e));
  }
}

/// Opens the stores and sync behind [BootScreen], then runs the app.
Future<void> _start(WidgetsBinding binding) async {
  // The start dial's clock, from its first frame.
  final dial = Stopwatch();
  binding.addPostFrameCallback((_) => dial.start());
  final support = await getApplicationSupportDirectory();
  final session = CameraSession(
    FujiCamera(
      Platform.isAndroid ? AndroidPtpTransport() : MacosPtpTransport(),
    ),
    SlotBackupStore(Directory(p.join(support.path, 'backups'))),
  );
  // 플랫폼이 연결된 카메라가 빠졌다고 알리면 다시 연결할 수 있게 한다.
  ptpChannel.setMethodCallHandler((call) async {
    if (call.method == 'detached') session.markDisconnected();
    // A camera was plugged in (or was already there at launch).
    if (call.method == 'attached') unawaited(session.connectAfterAttach());
  });
  // Ask the platform to report cameras from now on. Older builds and tests
  // have no such method; any other failure means unplugging goes unnoticed.
  unawaited(
    ptpChannel
        .invokeMethod<void>('watch')
        .then<void>(
          (_) {},
          onError: (Object e) {
            if (e is! MissingPluginException) {
              session.log.add('카메라 USB 연결 감지 실패: $e');
            }
          },
        ),
  );
  final library = LibraryStore(Directory(p.join(support.path, 'library')));
  await library.load();
  library.loadErrors.forEach(session.log.add);
  final (photos, placeLogger, drive) = await _openPhotos(support, session.log);
  final (sync, auth) = await _startSync(
    support,
    library,
    photos,
    session.log,
    drive,
  );

  // Ready: the opening always plays to the end, the turn and C1-C7 included
  // (asked 2026-12-02), however fast the stores loaded; then the mark flies
  // into the camera bar (motion K1).
  final reduced =
      binding.platformDispatcher.accessibilityFeatures.disableAnimations;
  if (!reduced && dial.elapsed < DialSpinLoader.introEnd) {
    await Future<void>.delayed(DialSpinLoader.introEnd - dial.elapsed);
  }
  runApp(
    MaterialApp(
      title: 'Recipe Slot Manager',
      theme: buildAppTheme(),
      builder: appThemeBuilder,
      scrollBehavior: const AppScrollBehavior(),
      home: AppShell(
        session: session,
        library: library,
        photos: photos,
        placeLogger: placeLogger,
        bluetooth: Platform.isAndroid ? ChannelBleLink() : null,
        headerActions: [
          SyncBar(
            sync: sync,
            auth: auth,
            deleteAccount: auth == null
                ? null
                : () async {
                    await Supabase.instance.client.rpc<void>(
                      'delete_my_account',
                    );
                  },
          ),
        ],
        landFromBoot: !reduced,
        bootAt: dial.elapsed,
      ),
    ),
  );
}

/// Loads the photo index, places and loadout logs and starts indexing on
/// its own. On the phone with Google set up, Drive folders are read over
/// the Drive API.
Future<(PhotosSetup, PlaceLogger, DriveClient?)> _openPhotos(
  Directory support,
  CameraLog log,
) async {
  final directory = Directory(p.join(support.path, 'photos'));
  final photoStore = PhotoIndexStore(directory);
  await photoStore.load();
  photoStore.loadErrors.forEach(log.add);
  final placeStore = PlaceStore(directory);
  await placeStore.load();
  placeStore.loadErrors.forEach(log.add);
  final placeLogs = PlaceLogStore(directory);
  await placeLogs.load();
  placeLogs.loadErrors.forEach(log.add);

  final phoneFolders = MediaFolderReader();
  final device = await DeviceIdentity.load(directory);
  final drive = Platform.isAndroid && GoogleConfig.isConfigured
      ? DriveClient(androidDriveToken)
      : null;
  final places = PlaceResolver(
    photos: photoStore,
    places: placeStore,
    geocoder: const PlatformGeocoder(),
    log: log,
    logs: placeLogs,
  );
  final indexer = PhotoIndexer(
    photoStore,
    readers: {
      PhotoSourceKind.folder: FolderReader(
        useBookmarks: Platform.isMacOS,
        onSourceRenewed: photoStore.saveSource,
      ),
      PhotoSourceKind.mediaFolder: phoneFolders,
      PhotoSourceKind.drive: ?drive == null ? null : DriveReader(drive),
    },
    log: log,
    places: places,
  );
  _autoIndexListener?.dispose();
  _autoIndexListener = startAutoIndex(indexer);

  final PhotosSetup setup = (
    store: photoStore,
    indexer: indexer,
    places: placeStore,
    logs: placeLogs,
    thumbnails: PhotoThumbnails(indexer),
    filter: ValueNotifier(const PhotoFilter()),
    mapTiles: true,
    addSource: (context) => Platform.isAndroid
        ? pickMediaFolderSource(phoneFolders)
        : pickFolderSource(useBookmarks: Platform.isMacOS),
    allowLocation: Platform.isAndroid
        ? () async => phoneFolders.requestAccess()
        : null,
    device: device,
    addDrive: drive == null
        ? null
        : (context) => pickDriveFolder(context, drive),
    reconnect: (context, row) => _reconnect(row, drive, phoneFolders),
  );
  // macOS 는 위치를 받지 않고 기록만 남긴다.
  final logger = PlaceLogger(
    store: placeLogs,
    locator: Platform.isAndroid ? const PlatformLocator() : null,
    log: log,
    resolver: places,
  );
  return (setup, logger, drive);
}

/// Connects a folder kept in the account on this device: a Drive folder over
/// the Drive API (phone), or the folder picker opened where it was (a Mac
/// folder, or Google Drive for desktop's folders).
Future<PhotoSource?> _reconnect(
  AccountSource row,
  DriveClient? drive,
  MediaFolderReader phoneFolders,
) async {
  if (row.isDrive && drive != null) {
    if (!await drive.allowed && !await drive.allow()) {
      throw const PhotoSourceException('Google 드라이브 접근이 허용되지 않았습니다');
    }
    return await driveSourceOf(row, drive) ??
        (throw PhotoSourceException('드라이브에서 ${row.name} 폴더를 찾지 못했습니다'));
  }
  if (Platform.isAndroid) return pickMediaFolderSource(phoneFolders);
  final home = AccountSource.realHome();
  return pickFolderSource(
    useBookmarks: Platform.isMacOS,
    initialDirectory: row.isDrive
        ? '$home/Library/CloudStorage'
        : AccountSource.expandHome(row.path ?? '~', home),
  );
}

/// How long Supabase may take to start before the app goes on without sync.
const _syncStartLimit = Duration(seconds: 15);

/// Initializes Supabase if configured and starts synchronization when signed
/// in, syncing the library along with [photos] index and loadout logs.
/// Returns `(null, null)` when Supabase is not configured or did not start.
Future<(SyncService?, GoTrueClient?)> _startSync(
  Directory support,
  LibraryStore library,
  PhotosSetup photos,
  CameraLog log,
  DriveClient? drive,
) async {
  if (!SupabaseConfig.isConfigured) return (null, null);
  try {
    // Only local storage is read here, so this is quick when it works. The
    // app is used without sync rather than held at the boot screen.
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.publishableKey,
    ).timeout(_syncStartLimit);
  } on Object catch (e) {
    log.add('동기화 시작 실패: $e');
    return (null, null);
  }
  final client = Supabase.instance.client;
  final sync = SyncService(
    library: library,
    remote: SupabaseRemoteLibrary(client),
    log: log,
    stateFile: File(p.join(support.path, 'sync.json')),
    photos: PhotoSync(
      photos: photos.store,
      logs: photos.logs,
      remote: SupabaseRemotePhotos(client),
      log: log,
      device: photos.device,
      // The phone reads the account's Drive folders without asking again.
      afterSources: drive == null
          ? null
          : () async {
              final device = photos.device!;
              if (await mirrorDriveSources(photos.store, device, drive) > 0) {
                unawaited(photos.indexer.indexAll());
              }
            },
    ),
  );
  await sync.loadState();
  if (client.auth.currentSession != null) unawaited(sync.sync());
  return (sync, client.auth);
}
