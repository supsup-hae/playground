import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Session _session(String token) => Session(
  accessToken: token,
  tokenType: 'bearer',
  user: const User(
    id: 'u',
    appMetadata: {},
    userMetadata: {},
    aud: '',
    createdAt: '',
  ),
);

void main() {
  group('맥 Google 로그인(브라우저)', () {
    late StreamController<AuthState> live;
    late List<Object> replay;
    Session? current;
    var opened = Completer<bool>();

    /// Like Supabase's stream: what came before is sent again on listen.
    Stream<AuthState> events() async* {
      for (final old in replay) {
        if (old is AuthState) {
          yield old;
        } else {
          yield* Stream<AuthState>.error(old);
        }
      }
      yield* live.stream;
    }

    BrowserGoogleSignIn flow() => BrowserGoogleSignIn.using(
      events: events,
      session: () => current,
      open: () => opened.future,
    );

    setUp(() {
      live = StreamController<AuthState>.broadcast();
      replay = [];
      current = null;
      opened = Completer<bool>();
    });

    test('예전 로그인 알림은 건너뛰고 브라우저에서 돌아온 로그인만 받는다', () async {
      replay = [
        AuthState(AuthChangeEvent.signedIn, _session('old')),
        AuthState(AuthChangeEvent.signedOut, null),
      ];
      var done = false;
      final result = flow().signIn().then((v) {
        done = true;
        return v;
      });
      await pumpEventQueue();
      expect(done, isFalse);

      opened.complete(true);
      await pumpEventQueue();
      expect(done, isFalse);

      current = _session('new');
      live.add(AuthState(AuthChangeEvent.signedIn, current));
      expect(await result, isTrue);
    });

    test('예전 오류는 건너뛴다', () async {
      replay = [Exception('old refresh error')];
      final result = flow().signIn();
      await pumpEventQueue();
      opened.complete(true);
      await pumpEventQueue();

      current = _session('new');
      live.add(AuthState(AuthChangeEvent.signedIn, current));
      expect(await result, isTrue);
    });

    test('브라우저가 열린 뒤의 오류는 알린다', () async {
      final result = flow().signIn();
      opened.complete(true);
      await pumpEventQueue();
      live.addError(Exception('bad link'));
      await expectLater(result, throwsException);
    });

    test('취소하면 false', () async {
      final google = flow();
      final result = google.signIn();
      opened.complete(true);
      await pumpEventQueue();
      google.cancel();
      expect(await result, isFalse);
    });
  });
}
