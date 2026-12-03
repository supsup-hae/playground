import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';
import 'package:recipe_slot_manager/ui/sync_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/sync_service_test.dart' show FakeRemote;

/// A signed-in client whose server answers [status] to the sign-out call.
Future<GoTrueClient> _signedIn({int status = 204}) async {
  final auth = GoTrueClient(
    url: 'http://localhost/auth/v1',
    autoRefreshToken: false,
    httpClient: MockClient((_) async => http.Response('', status)),
  );
  await auth.setInitialSession(
    jsonEncode(
      Session(
        accessToken: 'token',
        tokenType: 'bearer',
        expiresIn: 3600,
        refreshToken: 'refresh',
        user: const User(
          id: 'u',
          appMetadata: {},
          userMetadata: {},
          aud: '',
          email: 'me@example.com',
          createdAt: '',
        ),
      ).toJson(),
    ),
  );
  return auth;
}

void main() {
  testWidgets('Supabase 설정이 없으면 동기화 버튼은 비활성으로 보인다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SyncBar(sync: null, auth: null))),
    );

    final button = tester.widget<IconButton>(find.byType(IconButton));
    expect(find.byTooltip('동기화 설정 없음'), findsOneWidget);
    expect(button.onPressed, isNull);
  });

  group('로그아웃', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('sync_bar_test'));
    tearDown(() => root.deleteSync(recursive: true));

    Future<GoTrueClient> pump(WidgetTester tester, {int status = 204}) async {
      final auth = (await tester.runAsync(() => _signedIn(status: status)))!;
      final library = LibraryStore(Directory(p.join(root.path, 'library')));
      final sync = SyncService(
        library: library,
        remote: FakeRemote(),
        log: CameraLog(),
        stateFile: File(p.join(root.path, 'sync.json')),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SyncBar(sync: sync, auth: auth),
            ),
          ),
        ),
      );
      await tester.pump();
      return auth;
    }

    testWidgets('동기화 옆 계정 아이콘: 메뉴에 계정과 로그아웃, 물은 뒤 로그아웃하면 로그인 아이콘만 남는다', (
      tester,
    ) async {
      final auth = await pump(tester);
      expect(find.byTooltip('지금 동기화'), findsOneWidget);
      expect(find.byTooltip('계정 · me@example.com'), findsOneWidget);

      await tester.tap(find.byKey(SyncBar.accountKey));
      await tester.pumpAndSettle();
      expect(find.text('me@example.com'), findsOneWidget);
      await tester.tap(find.byKey(SyncBar.signOutKey));
      await tester.pumpAndSettle();
      expect(find.text('이 기기의 레시피와 사진 색인은 그대로 남습니다.'), findsOneWidget);

      await tester.tap(find.byKey(SyncBar.confirmSignOutKey));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(auth.currentSession, isNull);
      expect(find.byTooltip('로그인'), findsOneWidget);
      expect(find.byKey(SyncBar.accountKey), findsNothing);
    });

    testWidgets('취소하면 로그인된 채로 남는다', (tester) async {
      final auth = await pump(tester);
      await tester.tap(find.byKey(SyncBar.accountKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SyncBar.signOutKey));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(auth.currentSession, isNotNull);
    });

    test('서버에 닿지 못해도 이 기기에서는 로그아웃된다', () async {
      final auth = await _signedIn(status: 500);
      await signOutOf(auth);
      expect(auth.currentSession, isNull);
    });
  });
}
