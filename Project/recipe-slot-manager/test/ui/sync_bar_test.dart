import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:recipe_slot_manager/camera/camera_log.dart';
import 'package:recipe_slot_manager/library/library_store.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:recipe_slot_manager/sync/sync_service.dart';
import 'package:recipe_slot_manager/ui/sign_in_page.dart';
import 'package:recipe_slot_manager/ui/sync_bar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../sync/sync_service_test.dart' show FakeRemote;

UserIdentity _identity(String provider) => UserIdentity(
  id: provider,
  userId: 'u',
  identityData: const {},
  identityId: 'id-$provider',
  provider: provider,
  createdAt: '',
  lastSignInAt: '',
  updatedAt: '',
);

User _user(List<String> providers) => User(
  id: 'u',
  appMetadata: const {},
  userMetadata: const {},
  aud: '',
  email: 'me@example.com',
  createdAt: '',
  identities: [for (final p in providers) _identity(p)],
);

Session _session(List<String> providers) => Session(
  accessToken: 'token',
  tokenType: 'bearer',
  expiresIn: 3600,
  refreshToken: 'refresh',
  user: _user(providers),
);

/// A signed-in client whose server answers [status] to the sign-out call.
/// [providers] are the ways the account signs in; [requests] collects what
/// was asked of the server. Unlinking leaves only email on the server.
Future<GoTrueClient> _signedIn({
  int status = 204,
  List<String> providers = const ['email'],
  List<String>? requests,
}) async {
  var now = providers;
  final auth = GoTrueClient(
    url: 'http://localhost/auth/v1',
    autoRefreshToken: false,
    httpClient: MockClient((request) async {
      requests?.add('${request.method} ${request.url.path}');
      final path = request.url.path;
      if (request.method == 'GET' && path.endsWith('/user')) {
        return http.Response(jsonEncode(_user(now).toJson()), 200);
      }
      if (request.method == 'DELETE' && path.contains('/user/identities/')) {
        now = [
          for (final p in now)
            if (!path.endsWith('id-$p')) p,
        ];
        return http.Response('{}', 200);
      }
      if (path.endsWith('/token')) {
        return http.Response(jsonEncode(_session(now).toJson()), 200);
      }
      return http.Response('', status);
    }),
  );
  await auth.setInitialSession(jsonEncode(_session(providers).toJson()));
  return auth;
}

/// Records what it was asked to do; never finishes.
class _FakeGoogle implements GoogleSignInFlow {
  final links = <bool>[];

  @override
  Future<bool> signIn({
    void Function(GoogleStep step)? onStep,
    bool link = false,
  }) {
    links.add(link);
    return Completer<bool>().future;
  }

  @override
  void cancel() {}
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

    Future<GoTrueClient> pump(
      WidgetTester tester, {
      int status = 204,
      List<String> providers = const ['email'],
      List<String>? requests,
      GoogleSignInFlow? google,
    }) async {
      final auth = (await tester.runAsync(
        () =>
            _signedIn(status: status, providers: providers, requests: requests),
      ))!;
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
              child: SyncBar(sync: sync, auth: auth, googleFor: (_) => google),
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

  group('계정 잇기', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('sync_bar_link'));
    tearDown(() => root.deleteSync(recursive: true));

    Future<GoTrueClient> pump(
      WidgetTester tester, {
      required List<String> providers,
      List<String>? requests,
      GoogleSignInFlow? google,
    }) async {
      final auth = (await tester.runAsync(
        () => _signedIn(providers: providers, requests: requests),
      ))!;
      final sync = SyncService(
        library: LibraryStore(Directory(p.join(root.path, 'library'))),
        remote: FakeRemote(),
        log: CameraLog(),
        stateFile: File(p.join(root.path, 'sync.json')),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SyncBar(sync: sync, auth: auth, googleFor: (_) => google),
            ),
          ),
        ),
      );
      await tester.pump();
      return auth;
    }

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byKey(SyncBar.accountKey));
      await tester.pumpAndSettle();
    }

    testWidgets('이메일 계정: "Google 계정 잇기" 가 LINK 창을 열고 Google 단추가 잇기로 간다', (
      tester,
    ) async {
      final google = _FakeGoogle();
      await pump(tester, providers: ['email'], google: google);
      await openMenu(tester);
      expect(find.text('이메일 계정'), findsOneWidget);
      expect(find.byKey(SyncBar.setPasswordKey), findsNothing);
      expect(find.byKey(SyncBar.unlinkGoogleKey), findsNothing);
      await tester.tap(find.byKey(SyncBar.linkGoogleKey));
      await tester.pumpAndSettle();
      expect(find.text('LINK'), findsOneWidget);
      expect(find.text('me@example.com'), findsOneWidget);
      // Only the way out besides Google's own button.
      expect(find.text('닫기'), findsOneWidget);
      await tester.tap(find.byKey(SignInDialog.googleKey));
      await tester.pump(const Duration(milliseconds: 700));
      expect(google.links, [true]);
      expect(find.text('LINKING'), findsOneWidget);
    });

    testWidgets('Google 을 이 기기에서 쓸 수 없으면 잇기 항목이 없다', (tester) async {
      await pump(tester, providers: ['email']);
      await openMenu(tester);
      expect(find.byKey(SyncBar.linkGoogleKey), findsNothing);
      expect(find.byKey(SyncBar.signOutKey), findsOneWidget);
    });

    testWidgets('Google 계정: "비밀번호 만들기" 는 계정 이메일로 고정된 PASSWORD 창', (
      tester,
    ) async {
      await pump(tester, providers: ['google'], google: _FakeGoogle());
      await openMenu(tester);
      expect(find.text('Google 계정'), findsOneWidget);
      expect(find.byKey(SyncBar.linkGoogleKey), findsNothing);
      await tester.tap(find.byKey(SyncBar.setPasswordKey));
      await tester.pumpAndSettle();
      expect(find.text('PASSWORD'), findsWidgets);
      final email = tester.widget<TextField>(find.byKey(SignInDialog.emailKey));
      expect(email.controller!.text, 'me@example.com');
      expect(email.enabled, isFalse);
      expect(find.text('메일 보내기'), findsOneWidget);
      expect(find.text('로그인으로'), findsNothing);
    });

    testWidgets('둘 다: 물은 뒤 Google 연결을 끊으면 이메일 계정만 남는다', (tester) async {
      final requests = <String>[];
      final auth = await pump(
        tester,
        providers: ['email', 'google'],
        requests: requests,
        google: _FakeGoogle(),
      );
      await openMenu(tester);
      expect(find.text('Google · 이메일로 로그인'), findsOneWidget);
      await tester.tap(find.byKey(SyncBar.unlinkGoogleKey));
      await tester.pumpAndSettle();
      expect(find.text('이메일과 비밀번호로는 그대로 로그인할 수 있습니다.'), findsOneWidget);
      await tester.tap(find.byKey(SyncBar.confirmUnlinkKey));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(requests, contains('DELETE /auth/v1/user/identities/id-google'));
      expect(signInMethodsOf(auth.currentUser), (google: false, email: true));
    });
  });

  group('계정 삭제', () {
    late Directory root;

    setUp(() => root = Directory.systemTemp.createTempSync('sync_bar_delete'));
    tearDown(() => root.deleteSync(recursive: true));

    Future<GoTrueClient> pump(
      WidgetTester tester, {
      required Future<void> Function()? deleteAccount,
    }) async {
      final auth = (await tester.runAsync(_signedIn))!;
      final sync = SyncService(
        library: LibraryStore(Directory(p.join(root.path, 'library'))),
        remote: FakeRemote(),
        log: CameraLog(),
        stateFile: File(p.join(root.path, 'sync.json')),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SyncBar(
                sync: sync,
                auth: auth,
                googleFor: (_) => null,
                deleteAccount: deleteAccount,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      return auth;
    }

    Future<void> chooseDelete(WidgetTester tester) async {
      await tester.tap(find.byKey(SyncBar.accountKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SyncBar.deleteAccountKey));
      await tester.pumpAndSettle();
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(Duration.zero));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    testWidgets('물은 뒤 서버에서 계정을 지우고 이 기기에서 로그아웃한다', (tester) async {
      var deleted = 0;
      final auth = await pump(tester, deleteAccount: () async => deleted++);
      await chooseDelete(tester);
      expect(find.textContaining('되돌릴 수 없습니다'), findsOneWidget);

      await tester.tap(find.byKey(SyncBar.confirmDeleteAccountKey));
      await settle(tester);
      expect(deleted, 1);
      expect(auth.currentSession, isNull);
      expect(find.text('계정을 삭제했습니다'), findsOneWidget);
      expect(find.byTooltip('로그인'), findsOneWidget);
    });

    testWidgets('취소하면 지우지 않는다', (tester) async {
      var deleted = 0;
      final auth = await pump(tester, deleteAccount: () async => deleted++);
      await chooseDelete(tester);
      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();
      expect(deleted, 0);
      expect(auth.currentSession, isNotNull);
    });

    testWidgets('서버가 거절하면 로그인된 채로 남고 알린다', (tester) async {
      final auth = await pump(
        tester,
        deleteAccount: () async => throw Exception('no function'),
      );
      await chooseDelete(tester);
      await tester.tap(find.byKey(SyncBar.confirmDeleteAccountKey));
      await settle(tester);
      expect(auth.currentSession, isNotNull);
      expect(find.text('계정을 삭제하지 못했습니다'), findsOneWidget);
    });

    testWidgets('삭제 기능이 없으면 메뉴에 항목이 없다', (tester) async {
      await pump(tester, deleteAccount: null);
      await tester.tap(find.byKey(SyncBar.accountKey));
      await tester.pumpAndSettle();
      expect(find.byKey(SyncBar.deleteAccountKey), findsNothing);
      expect(find.byKey(SyncBar.signOutKey), findsOneWidget);
    });
  });
}
