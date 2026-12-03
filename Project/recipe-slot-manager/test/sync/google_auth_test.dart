import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('맥 Google 로그인(로그인 창)', () {
    late Completer<String> back;
    late List<String> exchanged;
    late List<GoogleStep> steps;

    late List<String> opened;

    BrowserGoogleSignIn flow() => BrowserGoogleSignIn.using(
      signInUrl: () async => 'https://example.supabase.co/auth/v1/authorize',
      linkUrl: () async =>
          'https://example.supabase.co/auth/v1/user/identities/authorize',
      authenticate: (url) {
        opened.add(url);
        return back.future;
      },
      exchange: (code) async => exchanged.add(code),
    );

    setUp(() {
      back = Completer<String>();
      exchanged = [];
      steps = [];
      opened = [];
    });

    test('잇기는 계정 잇기 주소를 열고, 돌아온 코드로 세션을 받는다', () async {
      final result = flow().signIn(link: true);
      await pumpEventQueue();
      expect(opened.single, endsWith('/user/identities/authorize'));
      back.complete('${GoogleConfig.macRedirect}?code=xyz');
      expect(await result, isTrue);
      expect(exchanged, ['xyz']);
    });

    test('창이 돌려준 주소의 코드로 로그인한다', () async {
      final result = flow().signIn(onStep: steps.add);
      await pumpEventQueue();
      expect(steps, [GoogleStep.choose]);

      back.complete('${GoogleConfig.macRedirect}?code=abc');
      expect(await result, isTrue);
      expect(exchanged, ['abc']);
      expect(steps, [GoogleStep.choose, GoogleStep.confirm]);
    });

    test('창을 닫으면 false', () async {
      final result = flow().signIn();
      back.completeError(PlatformException(code: 'CANCELED'));
      expect(await result, isFalse);
      expect(exchanged, isEmpty);
    });

    test('돌아온 주소에 오류가 있으면 AuthException', () async {
      final result = flow().signIn();
      back.complete(
        '${GoogleConfig.macRedirect}?error=access_denied'
        '&error_description=denied',
      );
      await expectLater(
        result,
        throwsA(isA<AuthException>().having((e) => e.message, 'm', 'denied')),
      );
    });

    test('취소하면 false, 늦게 온 주소는 쓰지 않는다', () async {
      final google = flow();
      final result = google.signIn();
      await pumpEventQueue();
      google.cancel();
      expect(await result, isFalse);
      back.complete('${GoogleConfig.macRedirect}?code=late');
      await pumpEventQueue();
      expect(exchanged, isEmpty);
    });
  });

  group('로그인 방법', () {
    User user({
      List<String> identities = const [],
      Map<String, dynamic>? meta,
    }) => User(
      id: 'u',
      appMetadata: meta ?? const {},
      userMetadata: const {},
      aud: '',
      createdAt: '',
      identities: [
        for (final p in identities)
          UserIdentity(
            id: p,
            userId: 'u',
            identityData: const {},
            identityId: 'i-$p',
            provider: p,
            createdAt: '',
            lastSignInAt: '',
            updatedAt: '',
          ),
      ],
    );

    test('이메일만, Google 만, 둘 다', () {
      expect(signInMethodsOf(user(identities: ['email'])), (
        google: false,
        email: true,
      ));
      expect(signInMethodsOf(user(identities: ['google'])), (
        google: true,
        email: false,
      ));
      expect(signInMethodsOf(user(identities: ['email', 'google'])), (
        google: true,
        email: true,
      ));
    });

    test('정체가 아직 없으면 app metadata 의 providers 로', () {
      expect(
        signInMethodsOf(
          user(
            meta: {
              'provider': 'email',
              'providers': ['email', 'google'],
            },
          ),
        ),
        (google: true, email: true),
      );
      expect(signInMethodsOf(null), (google: false, email: false));
    });
  });
}
