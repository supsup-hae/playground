import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/ui/sign_in_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sign-in that stays pending until [reply] completes.
class _PendingAuth extends Fake implements GoTrueClient {
  final reply = Completer<AuthResponse>();
  var signIns = 0;

  @override
  Future<AuthResponse> signInWithPassword({
    String? email,
    String? phone,
    required String password,
    String? captchaToken,
  }) {
    signIns++;
    return reply.future;
  }
}

void main() {
  testWidgets('로그인 중에 Enter 를 다시 눌러도 한 번만 보낸다', (tester) async {
    final auth = _PendingAuth();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SignInDialog(auth: auth)),
      ),
    );

    expect(find.text('로그인'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await tester.enterText(find.byType(TextField).last, 'secret');
    for (var i = 0; i < 2; i++) {
      // Done drops the focus, so focus the field again as a user would.
      await tester.showKeyboard(find.byType(TextField).last);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }

    expect(auth.signIns, 1);
    auth.reply.complete(AuthResponse());
    await tester.pump();
  });

  testWidgets('화면을 바꾸지 않고 SIGN IN 판 팝업으로 뜨고, 서비스 이름을 내보이지 않는다', (tester) async {
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                result = await showSignIn(context, _PendingAuth()),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('열기'), findsOneWidget, reason: '뒤 화면은 그대로');
    // [계정 만들기] [로그인] at the right edge at their own width.
    final dialog = tester.getRect(find.byType(Dialog));
    final signIn = tester.getRect(find.widgetWithText(FilledButton, '로그인'));
    final create = tester.getRect(
      find.widgetWithText(OutlinedButton, '계정 만들기'),
    );
    expect(signIn.width, lessThan(dialog.width / 3));
    expect(create.right, lessThan(signIn.left));
    expect(find.textContaining('Supabase'), findsNothing);

    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(result, isFalse);
  });

  testWidgets('로그인하는 동안 칸은 쉬고 단추 글자가 "로그인 중" 으로 바뀐다(도는 마크 없음)', (tester) async {
    final auth = _PendingAuth();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SignInDialog(auth: auth)),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await tester.enterText(find.byType(TextField).last, 'secret');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.widgetWithText(FilledButton, '로그인 중'), findsOneWidget);
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .map((f) => f.enabled),
      everyElement(isFalse),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    auth.reply.complete(AuthResponse());
    await tester.pump();
  });

  testWidgets('로그인이 거부되면 한국어로 알리고 다시 누를 수 있다', (tester) async {
    final auth = _PendingAuth();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SignInDialog(auth: auth)),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).first, 'a@example.com');
    await tester.enterText(find.byType(TextField).last, 'wrong');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();

    auth.reply.completeError(
      const AuthException(
        'Invalid login credentials',
        code: 'invalid_credentials',
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('이메일 또는 비밀번호가 맞지 않습니다'), findsOneWidget);
    expect(find.text('Invalid login credentials'), findsNothing);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, '로그인'))
          .onPressed,
      isNotNull,
    );
  });
}
