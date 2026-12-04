import 'dart:typed_data';

import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/photo/photo_info.dart';
import 'package:recipe_slot_manager/util/atomic_json.dart';

/// 사진 출처 종류.
enum PhotoSourceKind {
  /// 파일 시스템 폴더 (macOS). 위치는 절대 경로.
  folder,

  /// 휴대폰 내부 저장소의 폴더 (Android MediaStore). 위치는 `Pictures/FUJIFILM XApp/` 같은 상대 경로.
  mediaFolder,

  /// A Google Drive folder the app reads over the Drive API, on any device
  /// signed in to the same account. The location is the Drive folder id.
  drive,
}

/// 색인할 사진이 있는 곳.
final class PhotoSource {
  const PhotoSource({
    required this.id,
    required this.kind,
    required this.name,
    required this.location,
    this.bookmark,
    this.indexedAt,
    this.shownPath,
  });

  static const _errorMessage = '사진 폴더 형식 오류';

  factory PhotoSource.fromJson(Object? json) {
    if (json case {
      'id': final String id,
      'kind': final String kind,
      'name': final String name,
      'location': final String location,
    }) {
      return PhotoSource(
        id: id,
        kind: PhotoSourceKind.values.firstWhere(
          (k) => k.name == kind,
          orElse: () => throw FormatException(_errorMessage, kind),
        ),
        name: name,
        location: location,
        bookmark: optionalJsonString(json, 'bookmark', _errorMessage),
        indexedAt: optionalUtcDateTime(json, 'indexedAt', _errorMessage),
        shownPath: optionalJsonString(json, 'shownPath', _errorMessage),
      );
    }
    throw FormatException(_errorMessage, json);
  }

  final String id;
  final PhotoSourceKind kind;

  /// 화면에 보일 이름 (폴더 이름).
  final String name;

  /// 폴더 경로. [kind] 에 따라 절대 경로 또는 내부 저장소 상대 경로.
  final String location;

  /// macOS 보안 범위 북마크(base64). 다음 실행에서도 폴더를 읽는 데 쓴다.
  final String? bookmark;

  /// 마지막으로 색인을 마친 시각.
  final DateTime? indexedAt;

  /// Where the folder is, as people read it (a Drive folder's path such as
  /// `내 드라이브 › 사진 › Fujifilm`). Null: [location] reads well enough.
  final String? shownPath;

  /// Path prefix of the folders Google Drive for desktop shows on a Mac.
  static const macDriveMarker = '/Library/CloudStorage/GoogleDrive-';

  /// Photos kept in Google Drive: read over the Drive API, or a Mac folder
  /// that Google Drive for desktop keeps (D1).
  bool get isDrive =>
      kind == PhotoSourceKind.drive ||
      (kind == PhotoSourceKind.folder && location.contains(macDriveMarker));

  PhotoSource copyWith({
    String? location,
    String? bookmark,
    DateTime? indexedAt,
  }) => PhotoSource(
    id: id,
    kind: kind,
    name: name,
    location: location ?? this.location,
    bookmark: bookmark ?? this.bookmark,
    indexedAt: indexedAt ?? this.indexedAt,
    shownPath: shownPath,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'kind': kind.name,
    'name': name,
    'location': location,
    'bookmark': ?bookmark,
    if (indexedAt case final at?) 'indexedAt': at.toUtc().toIso8601String(),
    'shownPath': ?shownPath,
  };
}

/// 출처 안의 사진 파일. [id] 는 폴더면 출처 안 상대 경로, 휴대폰 폴더면 `content://` URI.
typedef PhotoFile = ({String id, String name, int size, int modifiedMs});

/// 사진 앞부분. [locationRedacted] 면 기기가 위치를 지운 사본을 준 것이다(Android 위치 권한 없음).
typedef PhotoHead = ({Uint8List bytes, bool locationRedacted});

/// 색인 항목 하나. 읽지 못한 사진은 [info] 대신 [error] 를 남긴다.
/// 다른 기기에서 동기화로 받은 사진의 출처 id. 이 기기에는 파일이 없다.
const otherDeviceSourceId = '';

final class IndexedPhoto {
  const IndexedPhoto({
    required this.sourceId,
    required this.file,
    this.info,
    this.error,
    this.locationRedacted = false,
  });

  static const _errorMessage = '사진 색인 형식 오류';

  factory IndexedPhoto.fromJson(Object? json) {
    if (json case {
      'sourceId': final String sourceId,
      'id': final String id,
      'name': final String name,
      'size': final int size,
      'modifiedMs': final int modifiedMs,
    }) {
      return IndexedPhoto(
        sourceId: sourceId,
        file: (id: id, name: name, size: size, modifiedMs: modifiedMs),
        info: switch (json['info']) {
          null => null,
          final info => PhotoInfo.fromJson(info),
        },
        error: optionalJsonString(json, 'error', _errorMessage),
        locationRedacted: json['locationRedacted'] == true,
      );
    }
    throw FormatException(_errorMessage, json);
  }

  final String sourceId;
  final PhotoFile file;
  final PhotoInfo? info;
  final String? error;
  final bool locationRedacted;

  /// 다른 기기에서 받은 사진. 파일이 없어 썸네일·원본을 읽을 수 없다.
  bool get fromOtherDevice => sourceId == otherDeviceSourceId;

  Map<String, Object> toJson() => {
    'sourceId': sourceId,
    'id': file.id,
    'name': file.name,
    'size': file.size,
    'modifiedMs': file.modifiedMs,
    if (info case final info?) 'info': info.toJson(),
    'error': ?error,
    if (locationRedacted) 'locationRedacted': true,
  };
}

/// 출처를 읽지 못함(폴더 없음, 권한 없음 등). 화면은 [message] 를 그대로 보인다.
final class PhotoSourceException implements Exception {
  const PhotoSourceException(this.message);

  final String message;

  @override
  String toString() => 'PhotoSourceException: $message';
}

/// 출처의 사진 목록과 사진 앞부분을 읽는다. 폴더(macOS)와 휴대폰 폴더(Android)가 따로 구현한다.
abstract interface class PhotoSourceReader {
  Future<List<PhotoFile>> list(PhotoSource source);

  /// 사진 앞 [length] 바이트. 사진 전체가 필요하면 파일보다 큰 값을 준다.
  Future<PhotoHead> readHead(
    PhotoSource source,
    PhotoFile file, {
    int length = jpegHeadBytes,
  });

  /// [list] 로 연 출처 접근을 닫는다. 색인이 끝나면(실패해도) 부른다.
  Future<void> close(PhotoSource source);
}
