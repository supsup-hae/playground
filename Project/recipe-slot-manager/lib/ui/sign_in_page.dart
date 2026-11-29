import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/brand_mark.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/plate_card.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Opens sign-in as a popup card over the screen (the save popup's card,
/// growing in like every cover). True once signed in.
Future<bool> showSignIn(BuildContext context, GoTrueClient auth) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (_) => SignInDialog(auth: auth),
    ) ??
    false;

/// 이메일과 비밀번호로 로그인하거나 가입한다. 로그인하면 true 를 돌려주며 닫힌다.
/// A SIGN IN plate like the other popups (Figma 35:2): while the request is
/// out the fields rest and the button's word rolls to "로그인 중"; a refusal
/// shakes the password field and outlines it in red.
class SignInDialog extends StatefulWidget {
  const SignInDialog({super.key, required this.auth});

  final GoTrueClient auth;

  static const width = 360.0;

  @override
  State<SignInDialog> createState() => _SignInDialogState();
}

class _SignInDialogState extends State<SignInDialog>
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
    final busy = _busy;
    return Dialog(
      // The plate card is the frame (as the restore and slot dialogs).
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: SignInDialog.width),
      child: SingleChildScrollView(
        child: PlateCard(
          title: 'SIGN IN',
          trailing: AppIconButton(
            look: IconButtonLook.plate,
            label: '닫기',
            onPressed: () => Navigator.of(context).pop(false),
            icon: const Icon(AppIcons.x, size: 16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: BrandMark(size: 44)),
                const SizedBox(height: AppSpacing.lg),
                TextField(
                  enabled: !busy,
                  decoration: const InputDecoration(labelText: '이메일'),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  onChanged: (v) => _email = v,
                ),
                const SizedBox(height: AppSpacing.md),
                AnimatedBuilder(
                  animation: _shake,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(shakeOffset(_shake.value), 0),
                    child: child,
                  ),
                  child: TextField(
                    enabled: !busy,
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
                // At the right edge at their own width, [secondary]
                // [primary] (button-layout.plan.md).
                Align(
                  alignment: Alignment.centerRight,
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton(
                        style: _tall,
                        onPressed: busy ? null : () => _submit(signUp: true),
                        child: const Text('계정 만들기'),
                      ),
                      FilledButton(
                        style: _tall,
                        // Stays lit while busy so "로그인 중" reads; a second
                        // press does nothing (_submit returns while busy).
                        onPressed: () => _submit(signUp: false),
                        // The word changes rather than a spinner turning inside
                        // the button. AnimatedSwitcher's own layout sizes to the
                        // word, so the button keeps its own width.
                        child: AnimatedSwitcher(
                          duration: AppMotion.of(context, AppMotion.fade),
                          child: Text(
                            busy ? '로그인 중' : '로그인',
                            key: ValueKey(busy),
                          ),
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
