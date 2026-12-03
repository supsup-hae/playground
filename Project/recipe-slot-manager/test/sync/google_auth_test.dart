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

    BrowserGoogleSignIn flow() => BrowserGoogleSignIn.using(
      signInUrl: () async => 'https://example.supabase.co/auth/v1/authorize',
      authenticate: (url) => back.future,
      exchange: (code) async => exchanged.add(code),
    );

    setUp(() {
      back = Completer<String>();
      exchanged = [];
      steps = [];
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
}
