import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/brand_spinner.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// 이메일과 비밀번호로 로그인하거나 가입한다. 로그인하면 true 를 돌려주며 닫힌다.
class SignInPage extends StatefulWidget {
  const SignInPage({super.key, required this.auth});

  final GoTrueClient auth;

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage>
    with SingleTickerProviderStateMixin {
  var _email = '';
  var _password = '';
  var _busy = false;
  String? _message;

  /// The server refused the sign-in: the password field turns red.
  var _refused = false;

  /// Shakes the password field once when the sign-in is refused.
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _refuse(String message) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _refused = true;
    });
    if (AppMotion.of(context, AppMotion.fade) != Duration.zero) {
      _shake.forward(from: 0);
    }
  }

  Future<void> _submit({required bool signUp}) async {
    // Enter on the password field can come again while a request is out.
    if (_busy) return;
    final email = _email.trim();
    if (email.isEmpty || _password.isEmpty) {
      setState(() => _message = '이메일과 비밀번호를 입력하세요');
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
      _refused = false;
    });
    try {
      final response = signUp
          ? await widget.auth.signUp(email: email, password: _password)
          : await widget.auth.signInWithPassword(
              email: email,
              password: _password,
            );
      if (!mounted) return;
      if (response.session != null) {
        Navigator.of(context).pop(true);
      } else {
        setState(() => _message = '확인 메일을 보냈습니다. 메일의 링크를 누른 뒤 로그인하세요');
      }
    } on AuthException catch (e) {
      // The server's own words are English; the usual refusal gets ours.
      _refuse(
        e.code == 'invalid_credentials' ? '이메일 또는 비밀번호가 맞지 않습니다' : e.message,
      );
    } on Exception catch (e) {
      if (mounted) setState(() => _message = '서버에 연결하지 못했습니다: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const Center(child: BackTile()),
        title: const Text('로그인'),
      ),
      body: Center(
        // Scrolls when the keyboard leaves too little room.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Reveal(child: Center(child: BrandMark(size: 44))),
                const SizedBox(height: AppSpacing.lg),
                Reveal(
                  index: 1,
                  child: TextField(
                    decoration: const InputDecoration(labelText: '이메일'),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.next,
                    onChanged: (v) => _email = v,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Reveal(
                  index: 2,
                  child: AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(shakeOffset(_shake.value), 0),
                      child: child,
                    ),
                    child: TextField(
                      decoration: InputDecoration(
                        labelText: '비밀번호',
                        enabledBorder: _refused ? _refusedBorder : null,
                      ),
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onChanged: (v) => _password = v,
                      onSubmitted: (_) => _submit(signUp: false),
                    ),
                  ),
                ),
                if (_message case final message?)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.sm),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        message,
                        style: TextStyle(
                          fontSize: 12,
                          color: _refused
                              ? AppColors.accent
                              : AppColors.textMuted,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.lg),
                Reveal(
                  index: 3,
                  child: Row(
                    spacing: AppSpacing.sm,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: _tall,
                          onPressed: _busy ? null : () => _submit(signUp: true),
                          child: const Text('계정 만들기'),
                        ),
                      ),
                      Expanded(
                        child: FilledButton(
                          style: _tall,
                          onPressed: _busy
                              ? null
                              : () => _submit(signUp: false),
                          child: _busy
                              ? const BrandSpinner(label: '로그인 중')
                              : const Text('로그인'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Both buttons are a full touch target tall (Figma 35:2).
final _tall = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size(0, AppControl.touchMin)),
);

const _refusedBorder = OutlineInputBorder(
  borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
  borderSide: BorderSide(color: AppColors.chip),
);
