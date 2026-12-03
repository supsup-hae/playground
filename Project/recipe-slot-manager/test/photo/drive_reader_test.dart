import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recipe_slot_manager/photo/account_sources.dart';
import 'package:recipe_slot_manager/photo/drive_reader.dart';
import 'package:recipe_slot_manager/photo/photo_source.dart';

void main() {
  /// Folder id → children (id, name, mimeType).
  final tree = <String, List<Map<String, Object?>>>{
    'root': [
      {'id': 'P', 'name': '사진', 'mimeType': DriveClient.folderType},
      {'id': 'D', 'name': 'Docs', 'mimeType': DriveClient.folderType},
    ],
    'P': [
      {'id': 'F', 'name': 'Fujifilm', 'mimeType': DriveClient.folderType},
      {
        'id': 'a',
        'name': 'DSCF0001.JPG',
        'mimeType': 'image/jpeg',
        'size': '1200',
        'modifiedTime': '2026-11-03T09:00:00Z',
      },
      {'id': 'r', 'name': 'DSCF0001.RAF', 'mimeType': 'image/x-fuji-raf'},
      {'id': 'h', 'name': '.hidden.jpg', 'mimeType': 'image/jpeg'},
    ],
    'F': [
      {'id': 'b', 'name': 'DSCF0002.jpeg', 'mimeType': 'image/jpeg'},
    ],
  };
  final ranges = <String>[];
  var tokens = 0;

  DriveClient client() => DriveClient(
    ({ask = false}) async {
      tokens++;
      return 'tok';
    },
    client: MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer tok');
      if (request.url.queryParameters['alt'] == 'media') {
        ranges.add(request.headers['Range']!);
        return http.Response.bytes(List.filled(10, 7), 206);
      }
      final q = request.url.queryParameters['q']!;
      final parent = RegExp(r"^'([^']+)' in parents").firstMatch(q)!.group(1)!;
      final onlyFolders = q.contains('mimeType =');
      final files = [
        for (final f in tree[parent] ?? const <Map<String, Object?>>[])
          if (!onlyFolders || f['mimeType'] == DriveClient.folderType) f,
      ];
      return http.Response(
        jsonEncode({'files': files}),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }),
  );

  test('폴더 목록은 이름 차례, 경로로 폴더를 찾는다', () async {
    final drive = client();
    expect(
      [for (final f in await drive.folders('root')) f.name],
      ['Docs', '사진'],
    );
    expect(await drive.findPath('사진/fujifilm'), 'F');
    expect(await drive.findPath('사진/없음'), isNull);
  });

  test('하위 폴더까지 JPEG 만, 숨은 파일은 빼고 읽는다', () async {
    final reader = DriveReader(client());
    const source = PhotoSource(
      id: 's',
      kind: PhotoSourceKind.drive,
      name: '사진',
      location: 'P',
    );
    final files = await reader.list(source);
    expect([for (final f in files) f.name]..sort(), [
      'DSCF0001.JPG',
      'DSCF0002.jpeg',
    ]);
    final a = files.firstWhere((f) => f.id == 'a');
    expect(a.size, 1200);
    expect(a.modifiedMs, DateTime.utc(2026, 11, 3, 9).millisecondsSinceEpoch);

    final head = await reader.readHead(source, a, length: 4);
    expect(head.bytes, hasLength(4));
    expect(ranges.last, 'bytes=0-3');
  });

  test('토큰은 한동안 다시 받지 않는다', () async {
    tokens = 0;
    final drive = client();
    await drive.folders('root');
    await drive.folders('P');
    expect(tokens, 1);
  });

  test('401 이면 토큰을 새로 받아 한 번 더 묻는다', () async {
    final given = ['stale', 'fresh'];
    final seen = <String>[];
    final drive = DriveClient(
      ({ask = false}) async => given.removeAt(0),
      client: MockClient((request) async {
        final auth = request.headers['Authorization']!;
        seen.add(auth);
        if (auth == 'Bearer stale') return http.Response('', 401);
        return http.Response(
          jsonEncode({'files': <Object>[]}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    expect(await drive.folders('root'), isEmpty);
    expect(seen, ['Bearer stale', 'Bearer fresh']);

    await drive.folders('root');
    expect(seen.last, 'Bearer fresh', reason: '새 토큰을 계속 쓴다');
  });

  test('이름에 / 가 있는 폴더도 경로로 찾는다', () async {
    final drive = DriveClient(
      ({ask = false}) async => 'tok',
      client: MockClient((request) async {
        final q = request.url.queryParameters['q']!;
        final parent = RegExp(r"^'([^']+)' in parents").firstMatch(q)!.group(1);
        final files = parent == 'root'
            ? [
                {
                  'id': 'Y',
                  'name': '2024/10',
                  'mimeType': DriveClient.folderType,
                },
              ]
            : <Object>[];
        return http.Response(
          jsonEncode({'files': files}),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    expect(await drive.findPath(DrivePath.join(['2024/10'])), 'Y');
  });

  test('허용하지 않았으면 한국어로 알린다', () async {
    final drive = DriveClient(
      ({ask = false}) async => null,
      client: MockClient((_) async => http.Response('', 500)),
    );
    expect(await drive.allowed, isFalse);
    await expectLater(
      drive.folders('root'),
      throwsA(
        isA<PhotoSourceException>().having(
          (e) => e.message,
          'message',
          contains('허용되지 않았습니다'),
        ),
      ),
    );
  });
}
