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
    await tester.pumpWidget(MaterialApp(home: SignInPage(auth: auth)));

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

  testWidgets('제목은 "로그인" 이고 서비스 이름을 내보이지 않는다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: SignInPage(auth: _PendingAuth())),
    );

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('로그인')),
      findsOneWidget,
    );
    expect(find.textContaining('Supabase'), findsNothing);
  });
}
