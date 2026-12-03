import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/photo/photo_source.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';

/// This install of the app: made once, kept on the device.
final class DeviceIdentity {
  const DeviceIdentity({
    required this.id,
    required this.name,
    required this.platform,
  });

  final String id;

  /// What people call the device (`MacBook Pro`, `Android 휴대폰`).
  final String name;

  /// `macos` or `android`.
  final String platform;

  static const _file = 'device.json';

  /// Reads the identity in [directory], making one the first time.
  static Future<DeviceIdentity> load(
    Directory directory, {
    String? name,
    String? platform,
  }) async {
    final file = File(p.join(directory.path, _file));
    final here = platform ?? Platform.operatingSystem;
    final called = name ?? _nameOf(here);
    try {
      final json = jsonDecode(await file.readAsString());
      if (json case {'id': final String id} when id.isNotEmpty) {
        return DeviceIdentity(id: id, name: called, platform: here);
      }
    } on Object {
      // No identity yet, or unreadable: make a new one.
    }
    final random = Random.secure();
    final id = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await writeJsonAtomically(file, {'id': id});
    return DeviceIdentity(id: id, name: called, platform: here);
  }

  static const _androidName = 'Android 휴대폰';

  static String _nameOf(String platform) => switch (platform) {
    'macos' => Platform.localHostname.replaceAll('.local', ''),
    'android' => _androidName,
    _ => platform,
  };

  /// Whether [name] tells this device apart from others of its platform
  /// (a Mac's own name does; the stand-in name every phone gets does not).
  bool get hasOwnName =>
      name.isNotEmpty && name != _androidName && name != platform;
}

/// A folder's place inside My Drive, written as names joined by `/`. A `/`
/// or `%` inside a name is escaped so the path splits back into the same
/// names.
abstract final class DrivePath {
  static String join(Iterable<String> names) =>
      [for (final n in names) n.replaceAll('%', '%25').replaceAll('/', '%2F')]
          .join('/');

  static List<String> split(String path) => [
    for (final part in path.split('/'))
      if (part.isNotEmpty)
        part
            .replaceAll('%2F', '/')
            .replaceAll('%2f', '/')
            .replaceAll('%25', '%'),
  ];
}

/// A photo folder as the account keeps it, so another device can show it,
/// read it (Drive) or offer to connect it again (a folder on a device).
///
/// No bookmark or permission goes up: those work only on the install that
/// made them. Paths under the home folder go up with `~`.
final class AccountSource {
  const AccountSource({
    required this.id,
    required this.kind,
    required this.name,
    required this.deviceId,
    required this.deviceName,
    required this.platform,
    this.path,
    this.drivePath,
    this.driveFolderId,
    this.count = 0,
    this.indexedAt,
  });

  /// `drive:<path in My Drive>` for a Drive folder (the same from every
  /// device), `dev:<device>:<source>` for a folder on one device.
  final String id;
  final PhotoSourceKind kind;
  final String name;

  /// The device that added it last.
  final String deviceId;
  final String deviceName;
  final String platform;

  /// Where it is on that device, home as `~` (folders only).
  final String? path;

  /// Where it is in My Drive, `사진/Fujifilm` (Drive folders, [DrivePath]).
  final String? drivePath;

  /// The Drive folder's id, once a device that reads Drive knows it.
  final String? driveFolderId;

  final int count;
  final DateTime? indexedAt;

  bool get isDrive => drivePath != null;

  static const _error = '계정 사진 폴더 형식 오류';

  factory AccountSource.fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'kind': final String kind,
          'name': final String name,
          'deviceId': final String deviceId,
          'deviceName': final String deviceName,
          'platform': final String platform,
        }
        when id.isNotEmpty) {
      return AccountSource(
        id: id,
        kind: PhotoSourceKind.values.firstWhere(
          (k) => k.name == kind,
          orElse: () => throw FormatException(_error, kind),
        ),
        name: name,
        deviceId: deviceId,
        deviceName: deviceName,
        platform: platform,
        path: optionalJsonString(json, 'path', _error),
        drivePath: optionalJsonString(json, 'drivePath', _error),
        driveFolderId: optionalJsonString(json, 'driveFolderId', _error),
        count: switch (json['count']) {
          final int n => n,
          _ => 0,
        },
        indexedAt: optionalUtcDateTime(json, 'indexedAt', _error),
      );
    }
    throw FormatException(_error, json);
  }

  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind.name,
    'name': name,
    'deviceId': deviceId,
    'deviceName': deviceName,
    'platform': platform,
    'path': ?path,
    'drivePath': ?drivePath,
    'driveFolderId': ?driveFolderId,
    'count': count,
    if (indexedAt case final at?) 'indexedAt': at.toUtc().toIso8601String(),
  };

  /// The account's record of [source] on [device].
  static AccountSource of(
    PhotoSource source,
    DeviceIdentity device, {
    int count = 0,
    String? home,
  }) {
    final drivePath = drivePathOf(source);
    return AccountSource(
      id: idOf(source, device),
      kind: drivePath != null && source.kind == PhotoSourceKind.folder
          ? PhotoSourceKind.drive
          : source.kind,
      name: source.name,
      deviceId: device.id,
      deviceName: device.name,
      platform: device.platform,
      path: source.kind == PhotoSourceKind.drive
          ? null
          : homeAsTilde(source.location, home),
      drivePath: drivePath,
      driveFolderId: source.kind == PhotoSourceKind.drive
          ? source.location
          : null,
      count: count,
      indexedAt: source.indexedAt,
    );
  }

  static String idOf(PhotoSource source, DeviceIdentity device) =>
      driveIdOf(source) ?? 'dev:${device.id}:${source.id}';

  /// The account id of a Drive folder (the same from every device), or null
  /// when [source] is not in My Drive.
  static String? driveIdOf(PhotoSource source) => switch (drivePathOf(source)) {
    final path? => 'drive:${path.toLowerCase()}',
    null => null,
  };

  /// The folder's path inside My Drive, or null when it is not in Drive (or
  /// is in a shared drive, which other devices cannot find by path).
  static String? drivePathOf(PhotoSource source) {
    if (source.kind == PhotoSourceKind.drive) return source.shownPath;
    final at = source.location.indexOf(PhotoSource.macDriveMarker);
    if (source.kind != PhotoSourceKind.folder || at < 0) return null;
    // …/GoogleDrive-<account>/My Drive/<path>
    final parts = p.split(
      source.location.substring(at + PhotoSource.macDriveMarker.length),
    );
    if (parts.length < 2 || !myDriveNames.contains(parts[1])) return null;
    return DrivePath.join(parts.skip(2));
  }

  /// What Google Drive for desktop calls My Drive.
  static const myDriveNames = {'My Drive', '내 드라이브'};

  /// [path] with the home folder written as `~`.
  static String homeAsTilde(String path, String? home) {
    final h = home ?? realHome();
    if (h == null || h.isEmpty) return path;
    if (path == h) return '~';
    return path.startsWith('$h/') ? '~${path.substring(h.length)}' : path;
  }

  /// The user's home folder, also from inside the Mac sandbox (whose HOME is
  /// the app's container).
  static String? realHome() {
    final home = Platform.environment['HOME'];
    if (home == null) return null;
    final at = home.indexOf('/Library/Containers/');
    return at < 0 ? home : home.substring(0, at);
  }

  /// [path] with `~` turned back into the home folder.
  static String expandHome(String path, String? home) {
    final h = home ?? realHome();
    if (h == null || !path.startsWith('~')) return path;
    return '$h${path.substring(1)}';
  }
}

/// The account's folders split for the sources panel.
typedef SourceGroups = ({
  /// Folders kept in the account that this device can connect: Drive
  /// folders, and this device's own folders from before a reinstall (told by
  /// the device's own name, so never for phones, which share one name).
  List<AccountSource> reconnect,

  /// Folders on other devices: shown, their photos come with sync.
  List<AccountSource> otherDevices,
});

/// Splits [account] against what this [device] already has ([local]).
SourceGroups groupAccountSources(
  List<AccountSource> account,
  List<PhotoSource> local,
  DeviceIdentity device,
) {
  final here = {for (final s in local) AccountSource.idOf(s, device)};
  final reconnect = <AccountSource>[];
  final others = <AccountSource>[];
  for (final row in account) {
    if (here.contains(row.id)) continue;
    if (row.isDrive) {
      reconnect.add(row);
    } else if (row.deviceId == device.id) {
      // Dropped on this device; its record goes at the next sync.
    } else if (device.hasOwnName &&
        row.platform == device.platform &&
        row.deviceName == device.name) {
      // This device before a reinstall.
      reconnect.add(row);
    } else {
      others.add(row);
    }
  }
  return (reconnect: reconnect, otherDevices: others);
}
