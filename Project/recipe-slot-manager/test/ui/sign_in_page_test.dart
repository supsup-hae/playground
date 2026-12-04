import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/google_button.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:recipe_slot_manager/ui/sign_in_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Sign-in and sign-up that stay pending until [reply] completes.
class _PendingAuth extends Fake implements GoTrueClient {
  var reply = Completer<AuthResponse>();
  var signIns = 0;
  var signUps = 0;
  var resends = 0;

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

  @override
  Future<AuthResponse> signUp({
    String? email,
    String? phone,
    required String password,
    String? emailRedirectTo,
    Map<String, dynamic>? data,
    String? captchaToken,
    OtpChannel channel = OtpChannel.sms,
  }) {
    signUps++;
    return reply.future;
  }

  @override
  Future<ResendResponse> resend({
    String? email,
    String? phone,
    required OtpType type,
    String? emailRedirectTo,
    String? captchaToken,
  }) async {
    resends++;
    return ResendResponse();
  }

  var resets = <String>[];
  var verified = <String>[];
  var passwords = <String>[];

  /// What the code check answers; null lets it through.
  AuthException? codeRefusal;

  /// What saving the new password answers; null saves it.
  AuthException? passwordRefusal;

  @override
  Session? currentSession;

  @override
  User? get currentUser => currentSession?.user;

  @override
  Future<void> resetPasswordForEmail(
    String email, {
    String? redirectTo,
    String? captchaToken,
  }) async => resets.add(email);

  @override
  Future<AuthResponse> verifyOTP({
    String? email,
    String? phone,
    String? token,
    required OtpType type,
    String? redirectTo,
    String? captchaToken,
    String? tokenHash,
  }) async {
    expect(type, OtpType.recovery);
    if (codeRefusal case final refusal?) throw refusal;
    verified.add(token!);
    final response = _signedIn();
    currentSession = response.session;
    return response;
  }

  @override
  Future<UserResponse> updateUser(
    UserAttributes attributes, {
    String? emailRedirectTo,
  }) async {
    if (passwordRefusal case final refusal?) throw refusal;
    passwords.add(attributes.password!);
    return UserResponse.fromJson({
      'id': 'u',
      'app_metadata': <String, dynamic>{},
      'user_metadata': <String, dynamic>{},
      'aud': '',
      'created_at': '',
    });
  }
}

AuthResponse _signedIn() => AuthResponse(
  session: Session(
    accessToken: 'token',
    tokenType: 'bearer',
    user: const User(
      id: 'u',
      appMetadata: {},
      userMetadata: {},
      aud: '',
      createdAt: '',
    ),
  ),
);

/// A Google sign-in that waits until [result] completes.
class _FakeGoogle implements GoogleSignInFlow {
  _FakeGoogle({this.cancelEnds = true});

  var result = Completer<bool>();
  void Function(GoogleStep step)? onStep;
  var canceled = 0;

  /// False like the phone, whose sign-in keeps going after a cancel.
  final bool cancelEnds;

  /// Whether the last call added Google to the account signed in.
  var linked = false;

  @override
  Future<bool> signIn({
    void Function(GoogleStep step)? onStep,
    bool link = false,
  }) {
    linked = link;
    this.onStep = onStep;
    onStep?.call(GoogleStep.choose);
    return result.future;
  }

  @override
  void cancel() {
    canceled++;
    if (cancelEnds && !result.isCompleted) result.complete(false);
  }
}

void main() {
  Future<_PendingAuth> pumpDialog(WidgetTester tester) async {
    final auth = _PendingAuth();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: SignInDialog(auth: auth)),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  Color? edgeOf(WidgetTester tester, Key key) => tester
      .widget<TextField>(find.byKey(key))
      .decoration
      ?.enabledBorder
      ?.borderSide
      .color;

  Color lamp(WidgetTester tester) =>
      (tester
                  .widget<AnimatedContainer>(find.byKey(SignInDialog.lampKey))
                  .decoration!
              as BoxDecoration)
          .color!;

  FilledButton primary(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('로그인 중에 Enter 를 다시 눌러도 한 번만 보낸다', (tester) async {
    final auth = await pumpDialog(tester);
    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'secret');
    for (var i = 0; i < 2; i++) {
      await tester.showKeyboard(find.byKey(SignInDialog.passwordKey));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
    }
    expect(auth.signIns, 1);
    auth.reply.complete(AuthResponse());
    await tester.pumpAndSettle();
  });

  testWidgets('V1: 창 전체가 뷰파인더, 로고 없이 SIGN IN 과 기록등, 단추는 오른쪽 끝', (tester) async {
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

    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.text('READY'), findsOneWidget);
    expect(find.byType(BrandMark), findsNothing, reason: '팝업 안 로고는 뺐다');
    expect(lamp(tester), AppColors.textMuted);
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
    expect(result, isFalse);
  });

  testWidgets('로그인하는 동안 칸은 쉬고 기록등이 빨갛게, 단추 글자는 "로그인 중"', (tester) async {
    final auth = await pumpDialog(tester);
    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'secret');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.widgetWithText(FilledButton, '로그인 중'), findsOneWidget);
    expect(find.text('WRITING'), findsOneWidget);
    expect(lamp(tester), AppColors.accent);
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .map((f) => f.enabled),
      everyElement(isFalse),
    );
    expect(find.byType(CircularProgressIndicator), findsNothing);
    auth.reply.complete(AuthResponse());
    await tester.pumpAndSettle();
  });

  testWidgets('로그인이 거부되면 한국어로, 비밀번호 칸이 빨갛게, 다시 쓰면 풀린다', (tester) async {
    final auth = await pumpDialog(tester);
    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'wrong');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    auth.reply.completeError(
      const AuthException(
        'Invalid login credentials',
        code: 'invalid_credentials',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('이메일 또는 비밀번호가 맞지 않습니다'), findsOneWidget);
    expect(find.text('Invalid login credentials'), findsNothing);
    expect(find.text('ERROR'), findsOneWidget);
    expect(edgeOf(tester, SignInDialog.passwordKey), AppColors.chip);
    expect(primary(tester).onPressed, isNotNull);

    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'again');
    await tester.pump();
    expect(find.text('이메일 또는 비밀번호가 맞지 않습니다'), findsNothing);
  });

  testWidgets('로그인되면 SAVED 를 보이고 셔터가 한 번 찰칵한 뒤 true 로 닫힌다', (tester) async {
    final auth = _PendingAuth();
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showSignIn(
              context,
              auth,
              flyTo: const Rect.fromLTWH(700, 560, 40, 40),
            ),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'secret');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    auth.reply.complete(_signedIn());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(find.text('SAVED'), findsOneWidget);
    expect(lamp(tester), AppColors.success);

    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(result, isTrue);
  });

  testWidgets('계정 만들기: 같은 창이 SIGN UP 이 되고 확인 칸이 열리며, 쓰는 동안 바로 알려 준다', (
    tester,
  ) async {
    final auth = await pumpDialog(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, '계정 만들기'));
    await tester.pumpAndSettle();
    expect(find.text('SIGN UP'), findsOneWidget);
    expect(find.byKey(SignInDialog.confirmKey), findsOneWidget);
    expect(primary(tester).onPressed, isNull, reason: '맞을 때만 눌린다');

    await tester.enterText(find.byKey(SignInDialog.emailKey), 'photo@exa');
    await tester.pump();
    expect(find.textContaining('이메일 형식이 아닙니다'), findsOneWidget);
    await tester.enterText(
      find.byKey(SignInDialog.emailKey),
      'photo@example.com',
    );
    await tester.pump();
    expect(find.text('사용할 수 있는 형식입니다'), findsOneWidget);
    expect(edgeOf(tester, SignInDialog.emailKey), AppColors.success);

    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'abcd1234');
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'abcd12');
    await tester.pump();
    expect(find.text('비밀번호가 일치하지 않습니다'), findsOneWidget);
    expect(primary(tester).onPressed, isNull);
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'abcd1234');
    await tester.pumpAndSettle();
    expect(find.text('비밀번호가 일치합니다'), findsOneWidget);
    expect(primary(tester).onPressed, isNotNull);

    // The eye shows both passwords.
    await tester.tap(find.byTooltip('비밀번호 보기'));
    await tester.pump();
    expect(
      tester
          .widgetList<TextField>(find.byType(TextField))
          .where((f) => f.obscureText),
      isEmpty,
    );
    expect(find.byTooltip('비밀번호 숨기기'), findsOneWidget);
    expect(auth.signUps, 0);
  });

  testWidgets('확인 메일을 보내면 CHECK MAIL 이 셔터 뒤에 나타나고, 로그인으로 돌아갈 수 있다', (
    tester,
  ) async {
    final auth = await pumpDialog(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, '계정 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(SignInDialog.emailKey),
      'photo@example.com',
    );
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'abcd1234');
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'abcd1234');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '계정 만들기'));
    await tester.pump();
    expect(auth.signUps, 1);
    auth.reply.complete(AuthResponse());
    await tester.pumpAndSettle();

    expect(find.text('CHECK MAIL'), findsOneWidget);
    expect(find.text('MAIL SENT'), findsOneWidget);
    expect(find.textContaining('photo@example.com'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, '메일 다시 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resends, 1);

    await tester.tap(find.widgetWithText(FilledButton, '로그인으로'));
    await tester.pumpAndSettle();
    expect(find.text('SIGN IN'), findsOneWidget);
    expect(find.byKey(SignInDialog.confirmKey), findsNothing);
  });

  testWidgets('이미 가입한 이메일이면 이메일 칸이 빨갛고 한국어로 알린다(옆으로 밀리지 않음)', (tester) async {
    final auth = await pumpDialog(tester);
    await tester.tap(find.widgetWithText(OutlinedButton, '계정 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(SignInDialog.emailKey),
      'photo@example.com',
    );
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'abcd1234');
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'abcd1234');
    await tester.pump();
    final before = tester.getTopLeft(find.byKey(SignInDialog.emailKey)).dx;
    await tester.tap(find.widgetWithText(FilledButton, '계정 만들기'));
    await tester.pump();
    auth.reply.completeError(
      const AuthException(
        'User already registered',
        code: 'user_already_exists',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('이미 가입한 이메일입니다'), findsOneWidget);
    expect(find.text('User already registered'), findsNothing);
    expect(edgeOf(tester, SignInDialog.emailKey), AppColors.chip);
    expect(tester.getTopLeft(find.byKey(SignInDialog.emailKey)).dx, before);
  });

  testWidgets('비밀번호를 잊었을 때: 메일 코드와 새 비밀번호로 바꾸고 로그인된다', (tester) async {
    final auth = await pumpDialog(tester);
    final forgot = find.widgetWithText(TextButton, '비밀번호를 잊었을 때');
    final signIn = find.widgetWithText(FilledButton, '로그인');
    final create = find.widgetWithText(OutlinedButton, '계정 만들기');
    expect(
      tester.getRect(forgot).top,
      greaterThan(
        tester.getRect(find.byKey(SignInDialog.passwordKey)).bottom - 1,
      ),
    );
    // The two buttons stay on one line.
    expect(tester.getRect(create).top, tester.getRect(signIn).top);

    await tester.tap(forgot);
    await tester.pumpAndSettle();
    expect(find.text('RESET'), findsOneWidget);
    expect(find.byKey(SignInDialog.passwordKey), findsNothing);
    expect(primary(tester).onPressed, isNull);

    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '메일 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resets, ['a@example.com']);
    expect(find.text('MAIL SENT'), findsOneWidget);
    expect(find.byKey(SignInDialog.codeKey), findsOneWidget);
    expect(primary(tester).onPressed, isNull);

    await tester.enterText(find.byKey(SignInDialog.codeKey), '123456');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'newpass12');
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'newpass12');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 바꾸기'));
    await tester.pumpAndSettle();
    expect(auth.verified, ['123456']);
    expect(auth.passwords, ['newpass12']);
  });

  testWidgets('재설정 코드가 틀리면 코드 칸이 빨갛고 한국어로 알린다', (tester) async {
    final auth = await pumpDialog(tester)
      ..codeRefusal = const AuthException(
        'Token has expired or is invalid',
        code: 'otp_expired',
      );
    await tester.tap(find.widgetWithText(TextButton, '비밀번호를 잊었을 때'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '메일 보내기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(SignInDialog.codeKey), '000000');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'newpass12');
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'newpass12');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 바꾸기'));
    await tester.pumpAndSettle();

    expect(
      find.text('인증 코드가 맞지 않거나 유효 시간이 지났습니다. 메일을 다시 보내세요'),
      findsOneWidget,
    );
    expect(edgeOf(tester, SignInDialog.codeKey), AppColors.chip);
    expect(auth.passwords, isEmpty);

    await tester.tap(find.widgetWithText(OutlinedButton, '메일 다시 보내기'));
    await tester.pumpAndSettle();
    expect(auth.resets, hasLength(2));
    expect(
      tester
          .widget<TextField>(find.byKey(SignInDialog.codeKey))
          .controller!
          .text,
      isEmpty,
    );
  });
  testWidgets('재설정 코드는 맞고 새 비밀번호가 거부된 채 닫아도 로그인된 것으로 돌려준다', (tester) async {
    final auth = _PendingAuth()
      ..passwordRefusal = const AuthException(
        'New password should be different from the old password.',
        code: 'same_password',
      );
    bool? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showSignIn(context, auth),
            child: const Text('열기'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, '비밀번호를 잊었을 때'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(SignInDialog.emailKey), 'a@example.com');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '메일 보내기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(SignInDialog.codeKey), '123456');
    await tester.enterText(find.byKey(SignInDialog.passwordKey), 'oldpass12');
    await tester.enterText(find.byKey(SignInDialog.confirmKey), 'oldpass12');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 바꾸기'));
    await tester.pumpAndSettle();
    expect(find.text('이전과 다른 비밀번호를 입력하세요'), findsOneWidget);

    await tester.tap(find.byIcon(AppIcons.x));
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(result, isTrue);
  });

  group('Google 로 계속 (L1)', () {
    Future<bool?> Function() open(WidgetTester tester, _FakeGoogle google) {
      bool? result;
      final auth = _PendingAuth();
      return () async {
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    result = await showSignIn(context, auth, google: google),
                child: const Text('열기'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('열기'));
        await tester.pumpAndSettle();
        return result;
      };
    }

    testWidgets('Google 단추는 맨 위, 그 아래 "또는 이메일"', (tester) async {
      final google = _FakeGoogle();
      await open(tester, google)();
      final button = tester.getRect(find.byKey(SignInDialog.googleKey));
      final email = tester.getRect(find.byKey(SignInDialog.emailKey));
      expect(button.bottom, lessThan(email.top));
      expect(find.text('Google로 계속'), findsOneWidget);
      expect(find.text('또는 이메일'), findsOneWidget);
      // B1: Google's own dark button with its colour G.
      expect(
        find.descendant(
          of: find.byKey(SignInDialog.googleKey),
          matching: find.byType(Image),
        ),
        findsOneWidget,
      );
      expect(
        tester.widget(find.byKey(SignInDialog.googleKey)),
        isA<GoogleSignInButton>(),
      );
    });

    testWidgets('Google 이 없으면 단추도 없다', (tester) async {
      await pumpDialog(tester);
      expect(find.byKey(SignInDialog.googleKey), findsNothing);
      expect(find.text('또는 이메일'), findsNothing);
    });

    testWidgets(
      '연결 중: GOOGLE · LINKING, Google 로 갔다가 돌아오고 LINKED 뒤 true 로 닫힌다',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final google = _FakeGoogle();
        bool? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result = await showSignIn(
                  context,
                  _PendingAuth(),
                  google: google,
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('열기'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(SignInDialog.googleKey));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('GOOGLE'), findsOneWidget);
        expect(find.text('LINKING'), findsOneWidget);
        expect(find.byKey(SignInDialog.linkStepsKey), findsOneWidget);
        expect(find.bySemanticsLabel('Google에서 로그인하세요'), findsOneWidget);
        expect(find.text('끝나면 이 창으로 돌아옵니다'), findsOneWidget);
        expect(lamp(tester), AppColors.accent);
        // G5: at Google the mark is out of focus.
        ImageFiltered mark() => tester.widget(
          find.descendant(
            of: find.byKey(SignInDialog.linkStepsKey),
            matching: find.byType(ImageFiltered),
          ),
        );
        expect(mark().enabled, isTrue);
        // M2: the account icon, never Google's logo on its own.
        expect(
          find.descendant(
            of: find.byKey(SignInDialog.linkStepsKey),
            matching: find.byIcon(AppIcons.userCircle),
          ),
          findsOneWidget,
        );

        google.onStep!(GoogleStep.confirm);
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.bySemanticsLabel('계정 확인 중'), findsOneWidget);

        google.result.complete(true);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('LINKED'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 440));
        expect(mark().enabled, isFalse, reason: '로그인되면 초점이 맞는다');
        expect(
          find.descendant(
            of: find.byKey(SignInDialog.linkStepsKey),
            matching: find.text('동기화를 이어갑니다'),
          ),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(result, isTrue);
        semantics.dispose();
      },
    );

    testWidgets('취소하면 모서리가 풀리고 이메일 칸이 돌아온다', (tester) async {
      final google = _FakeGoogle();
      await open(tester, google)();
      await tester.tap(find.byKey(SignInDialog.googleKey));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(SignInDialog.emailKey), findsNothing);

      await tester.tap(find.widgetWithText(OutlinedButton, '취소'));
      await tester.pumpAndSettle();
      expect(google.canceled, 1);
      expect(find.text('SIGN IN'), findsOneWidget);
      expect(find.text('READY'), findsOneWidget);
      expect(find.byKey(SignInDialog.emailKey), findsOneWidget);
      expect(lamp(tester), AppColors.textMuted);
    });

    testWidgets('취소한 뒤 늦게 온 성공은 창을 움직이지 않는다', (tester) async {
      final google = _FakeGoogle(cancelEnds: false);
      await open(tester, google)();
      await tester.tap(find.byKey(SignInDialog.googleKey));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.tap(find.widgetWithText(OutlinedButton, '취소'));
      await tester.pumpAndSettle();
      expect(find.byKey(SignInDialog.emailKey), findsOneWidget);

      google.result.complete(true);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('LINKED'), findsNothing);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byKey(SignInDialog.emailKey), findsOneWidget);
    });

    testWidgets('계정 확인 중에는 취소할 수 없다', (tester) async {
      final google = _FakeGoogle();
      await open(tester, google)();
      await tester.tap(find.byKey(SignInDialog.googleKey));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      OutlinedButton cancel() => tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, '취소'),
      );
      expect(cancel().onPressed, isNotNull);
      google.onStep!(GoogleStep.confirm);
      await tester.pump(const Duration(milliseconds: 200));
      expect(cancel().onPressed, isNull);
      google.result.complete(false);
      await tester.pumpAndSettle();
    });

    testWidgets('서버가 거부하면 ERROR 와 한국어 문구, 폼으로 돌아온다', (tester) async {
      final google = _FakeGoogle();
      await open(tester, google)();
      await tester.tap(find.byKey(SignInDialog.googleKey));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      google.result.completeError(Exception('network'));
      await tester.pumpAndSettle();
      expect(find.text('ERROR'), findsOneWidget);
      expect(find.text('Google로 로그인하지 못했습니다'), findsOneWidget);
      expect(find.byKey(SignInDialog.googleKey), findsOneWidget);
    });

    testWidgets('계정 잇기(LINK): 다른 계정의 Google 이면 한국어로 알리고 단추로 돌아온다', (
      tester,
    ) async {
      final google = _FakeGoogle();
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showLinkGoogle(context, _PendingAuth(), google: google),
              child: const Text('열기'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
      expect(find.text('LINK'), findsOneWidget);
      expect(find.text('또는 이메일'), findsNothing);
      await tester.tap(find.byKey(SignInDialog.googleKey));
      await tester.pump(const Duration(milliseconds: 400));
      expect(google.linked, isTrue);
      google.result.completeError(
        const AuthException('exists', code: 'identity_already_exists'),
      );
      await tester.pumpAndSettle();
      expect(find.text('이 Google 계정은 이미 다른 계정에 연결되어 있습니다'), findsOneWidget);
      expect(find.byKey(SignInDialog.googleKey), findsOneWidget);
    });
  });
}
