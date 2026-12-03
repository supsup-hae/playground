import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:recipe_slot_manager/import/jpeg_exif.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';

/// A folder in Google Drive.
typedef DriveFolder = ({String id, String name});

/// Gives a Drive access token. [ask] may show Google's consent; without it
/// null means Drive was not allowed yet.
typedef DriveToken = Future<String?> Function({bool ask});

/// The few Drive API v3 calls the app makes, read-only.
class DriveClient {
  DriveClient(this._token, {http.Client? client})
    : _http = client ?? http.Client();

  final DriveToken _token;
  final http.Client _http;

  /// Google's tokens last an hour; one is kept a little less than that.
  String? _kept;
  DateTime? _keptAt;
  static const _keep = Duration(minutes: 45);

  static const _api = 'https://www.googleapis.com/drive/v3/files';
  static const folderType = 'application/vnd.google-apps.folder';

  /// Whether Drive can be read without asking.
  Future<bool> get allowed async => await _token() != null;

  /// Asks for Drive (Google's consent). True when allowed.
  Future<bool> allow() async => await _token(ask: true) != null;

  Future<Map<String, String>> _headers({Map<String, String>? more}) async {
    final at = _keptAt;
    final fresh = at != null && DateTime.now().difference(at) < _keep;
    final token = fresh ? _kept : await _token();
    if (!fresh && token != null) {
      _kept = token;
      _keptAt = DateTime.now();
    }
    if (token == null) {
      throw const PhotoSourceException('Google 드라이브 접근이 허용되지 않았습니다');
    }
    return {'Authorization': 'Bearer $token', ...?more};
  }

  /// A GET with the kept token. On 401 (the token ran out early) the token
  /// is dropped and the request is made once more with a new one.
  Future<http.Response> _get(Uri uri, {Map<String, String>? more}) async {
    final response = await _http.get(uri, headers: await _headers(more: more));
    if (response.statusCode != 401) return response;
    _kept = null;
    _keptAt = null;
    return _http.get(uri, headers: await _headers(more: more));
  }

  /// Every page of a files.list query.
  Future<List<Map<String, Object?>>> _list(String q, String fields) async {
    final out = <Map<String, Object?>>[];
    String? page;
    do {
      final uri = Uri.parse(_api).replace(
        queryParameters: {
          'q': q,
          'fields': 'nextPageToken,files($fields)',
          'pageSize': '1000',
          'spaces': 'drive',
          'pageToken': ?page,
        },
      );
      final response = await _get(uri);
      if (response.statusCode != 200) {
        throw PhotoSourceException('드라이브를 읽지 못했습니다 (${response.statusCode})');
      }
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json case {'files': final List<dynamic> files}) {
        out.addAll(files.whereType<Map<String, Object?>>());
      }
      page = switch (json) {
        {'nextPageToken': final String next} => next,
        _ => null,
      };
    } while (page != null);
    return out;
  }

  static String _quoted(String s) =>
      "'${s.replaceAll(r'\', r'\\').replaceAll("'", r"\'")}'";

  /// Folders right inside [parent] (`root` is My Drive), by name.
  Future<List<DriveFolder>> folders(String parent) async {
    final rows = await _list(
      '${_quoted(parent)} in parents and mimeType = ${_quoted(folderType)} '
          'and trashed = false',
      'id,name',
    );
    final list = [
      for (final r in rows)
        if (r case {'id': final String id, 'name': final String name})
          (id: id, name: name),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  /// The folder at [path] in My Drive (`사진/Fujifilm`, [DrivePath]), or null.
  Future<String?> findPath(String path) async {
    var at = 'root';
    for (final part in DrivePath.split(path)) {
      final match = (await folders(at))
          .where((f) => f.name.toLowerCase() == part.toLowerCase());
      if (match.isEmpty) return null;
      at = match.first.id;
    }
    return at;
  }

  /// JPEG photos in [folder] and the folders under it.
  Future<List<PhotoFile>> photos(String folder) async {
    final files = <PhotoFile>[];
    final queue = [folder];
    final seen = <String>{};
    while (queue.isNotEmpty) {
      final at = queue.removeLast();
      if (!seen.add(at)) continue;
      final rows = await _list(
        '${_quoted(at)} in parents and trashed = false',
        'id,name,mimeType,size,modifiedTime',
      );
      for (final r in rows) {
        final id = r['id'], name = r['name'], type = r['mimeType'];
        if (id is! String || name is! String || name.startsWith('.')) {
          continue;
        }
        if (type == folderType) {
          queue.add(id);
        } else if (_jpeg.hasMatch(name)) {
          files.add((
            id: id,
            name: name,
            size: int.tryParse('${r['size'] ?? ''}') ?? 0,
            modifiedMs:
                DateTime.tryParse('${r['modifiedTime'] ?? ''}')
                    ?.millisecondsSinceEpoch ??
                0,
          ));
        }
      }
    }
    return files;
  }

  static final _jpeg = RegExp(r'\.jpe?g$', caseSensitive: false);

  /// The first [length] bytes of a file (a Range request, so a large photo
  /// is not downloaded whole for its EXIF).
  Future<Uint8List> head(String fileId, int length) async {
    final uri = Uri.parse('$_api/$fileId')
        .replace(queryParameters: {'alt': 'media'});
    final response = await _get(uri, more: {'Range': 'bytes=0-${length - 1}'});
    if (response.statusCode != 200 && response.statusCode != 206) {
      throw PhotoSourceException('드라이브 사진을 읽지 못했습니다 (${response.statusCode})');
    }
    final bytes = response.bodyBytes;
    return bytes.length > length ? bytes.sublist(0, length) : bytes;
  }
}

/// Reads a [PhotoSourceKind.drive] source (its location is the folder id)
/// over the Drive API (D2).
class DriveReader implements PhotoSourceReader {
  DriveReader(this.client);

  final DriveClient client;

  @override
  Future<List<PhotoFile>> list(PhotoSource source) =>
      client.photos(source.location);

  @override
  Future<PhotoHead> readHead(
    PhotoSource source,
    PhotoFile file, {
    int length = jpegHeadBytes,
  }) async =>
      (bytes: await client.head(file.id, length), locationRedacted: false);

  @override
  Future<void> close(PhotoSource source) async {}
}
