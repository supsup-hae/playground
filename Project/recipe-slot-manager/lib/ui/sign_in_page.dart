import 'dart:math' as math;

import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:recipe_slot_manager/design/screen_parts.dart';
import 'package:recipe_slot_manager/design/app_icon_button.dart';
import 'package:recipe_slot_manager/design/app_icons.dart';
import 'package:recipe_slot_manager/design/google_button.dart';
import 'package:recipe_slot_manager/design/motion.dart';
import 'package:recipe_slot_manager/design/tokens.dart';
import 'package:recipe_slot_manager/sync/google_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Opens sign-in as a popup over the screen. True once signed in. [flyTo]
/// is where the sync control is (global): a successful sign-in shrinks the
/// window into it, like a photo going to the gallery.
///
/// Also true when the window was closed with a session anyway: a reset code
/// signs the user in before the new password is saved, and that can fail.
Future<bool> showSignIn(
  BuildContext context,
  GoTrueClient auth, {
  Rect? flyTo,
  GoogleSignInFlow? google,
}) async {
  final done = await showAppDialog<bool>(
    context: context,
    builder: (_) => SignInDialog(auth: auth, flyTo: flyTo, google: google),
  );
  return done == true || auth.currentSession != null;
}

/// Adds Google to the account signed in (account menu, 2026-12-03): the
/// same window, headed LINK, with only Google's button; the trip to Google
/// is the sign-in's (G5). True once linked.
Future<bool> showLinkGoogle(
  BuildContext context,
  GoTrueClient auth, {
  required GoogleSignInFlow google,
}) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (_) => SignInDialog(
        auth: auth,
        google: google,
        purpose: SignInPurpose.linkGoogle,
      ),
    ) ==
    true;

/// Gives an account made with Google a password, so its email signs in too
/// (account menu). It is the reset in the same window, on the account's own
/// email: a mailed code, then the new password. True once saved.
Future<bool> showSetPassword(BuildContext context, GoTrueClient auth) async =>
    await showAppDialog<bool>(
      context: context,
      builder: (_) =>
          SignInDialog(auth: auth, purpose: SignInPurpose.setPassword),
    ) ==
    true;

/// What [SignInDialog] opens for.
enum SignInPurpose {
  /// Sign in or sign up.
  signIn,

  /// Add Google to the account signed in.
  linkGoogle,

  /// Give the account signed in a password.
  setPassword,
}

/// Sign-in and sign-up in one window that is a camera viewfinder
/// (board `SignInViewfinder` V1, `SignUp` U1; 2026-12-01):
///
/// * the head names the mode (SIGN IN / SIGN UP, changing without motion)
///   with a record lamp: grey at rest, blinking red while a request is out,
///   green when it worked, red when refused;
/// * a dark viewfinder with corner marks and a readout (READY, WRITING,
///   SAVED, MAIL SENT, ERROR) holds the fields;
/// * opening, the viewfinder powers on once; the shutter clicks once, at
///   the result only; a sign-in then flies into the sync control;
/// * the sign-up mode opens a confirm field under the password and tells as
///   you type whether the email, the password rules and the confirmation
///   are right; the button works only when they are;
/// * a sent confirmation mail shows CHECK MAIL behind the shutter;
/// * "비밀번호를 잊었을 때" (sign-in, under the password) asks for a reset mail; behind
///   the shutter the mail's code and a new password are entered in the same
///   window, then it signs in like a sign-in (2026-12-02);
/// * every other change inside the window comes into focus in place (no
///   sideways slides); a refusal shakes the field it is about;
/// * with [google], Google's own dark button (B1) tops the form (L1,
///   2026-12-02). While Google's chooser or the Mac's sign-in window is open
///   (LINKING) the account icon is out of focus and a frame around it hunts;
///   it sharpens when Google answers and snaps in green (LINKED) before the
///   usual click and flight (G5 with M2, 2026-12-03). Backing out brings the
///   form back;
/// * [purpose] opens the same window to add Google to the account signed in
///   (LINK) or to give it a password (PASSWORD, the reset on its own email).
class SignInDialog extends StatefulWidget {
  const SignInDialog({
    super.key,
    required this.auth,
    this.flyTo,
    this.google,
    this.purpose = SignInPurpose.signIn,
  });

  final GoTrueClient auth;
  final Rect? flyTo;
  final SignInPurpose purpose;

  /// Google sign-in for this platform; null hides the button.
  final GoogleSignInFlow? google;

  static const googleKey = ValueKey('sign-in-google');
  static const linkStepsKey = ValueKey('sign-in-link-steps');

  static const width = 360.0;

  /// The sign-up password rules (an example until it is matched with the
  /// server's settings): at least [minLength], letters and digits.
  static const minLength = 8;

  static const emailKey = ValueKey('sign-in-email');
  static const passwordKey = ValueKey('sign-in-password');
  static const confirmKey = ValueKey('sign-in-confirm');
  static const codeKey = ValueKey('sign-in-code');
  static const lampKey = ValueKey('sign-in-lamp');
  static const shutterKey = ValueKey('sign-in-shutter');

  static bool emailLooksRight(String v) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim());
  static bool longEnough(String v) => v.length >= minLength;
  static bool mixed(String v) =>
      RegExp('[A-Za-z가-힣]').hasMatch(v) && RegExp('[0-9]').hasMatch(v);

  @override
  State<SignInDialog> createState() => _SignInDialogState();
}

enum _Phase { idle, busy, saved, sent, refused }

/// What the window is for. The head names it.
enum _Mode { signIn, signUp, reset, link }

class _SignInDialogState extends State<SignInDialog>
    with TickerProviderStateMixin {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _code = TextEditingController();

  var _mode = _Mode.signIn;
  bool get _signUp => _mode == _Mode.signUp;

  /// Reset: the code was accepted, so the user is signed in and only the
  /// new password is left to save.
  var _verified = false;
  var _phase = _Phase.idle;
  var _shown = false;

  /// What was refused and why, in plain Korean.
  String? _message;
  _Field? _refusedField;

  /// The view inside the viewfinder after a mail went out: CHECK MAIL
  /// (sign-up) or the code and new password (reset).
  var _mailSent = false;

  /// Opening: the viewfinder powers on, once.
  late final _power = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );

  /// Busy: the lamp blinks.
  late final _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// The shutter: closes in 80ms, opens in 160ms (200 for the mail view).
  late final _shutter = AnimationController(vsync: this);

  /// The window flying into the sync control.
  late final _fly = AnimationController(vsync: this, duration: AppMotion.slide);

  /// A refusal's shake on the field it is about.
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  /// Linked: the corners snap in once and settle (focus locked).
  late final _lock = AnimationController(vsync: this, duration: AppMotion.move);

  /// Where a Google sign-in is; null when not linking. [_linked] once the
  /// server has a session.
  GoogleStep? _googleStep;
  var _linked = false;
  bool get _linking => _googleStep != null;

  /// Counts Google attempts; an attempt backed out of (or replaced) no
  /// longer moves the window when its answer comes late.
  var _googleTry = 0;

  bool get _still => AppMotion.reduced(context);

  /// Setting a password: the email is the account's own and stays put.
  bool get _ownEmail => widget.purpose == SignInPurpose.setPassword;

  @override
  void initState() {
    super.initState();
    switch (widget.purpose) {
      case SignInPurpose.signIn:
        break;
      case SignInPurpose.linkGoogle:
        _mode = _Mode.link;
      case SignInPurpose.setPassword:
        _mode = _Mode.reset;
        _email.text = widget.auth.currentUser?.email ?? '';
    }
    for (final c in [_email, _password, _confirm, _code]) {
      c.addListener(_typed);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_power.status == AnimationStatus.dismissed) {
      _still ? _power.value = 1 : _power.forward();
    }
  }

  @override
  void dispose() {
    for (final c in [_email, _password, _confirm, _code]) {
      c.dispose();
    }
    _power.dispose();
    _blink.dispose();
    _shutter.dispose();
    _fly.dispose();
    _shake.dispose();
    _lock.dispose();
    super.dispose();
  }

  /// Typing clears a refusal and updates the hints.
  void _typed() => setState(() {
    if (_phase == _Phase.refused) {
      _phase = _Phase.idle;
      _message = null;
      _refusedField = null;
    }
  });

  void _setBusy(bool busy) {
    setState(() => _phase = busy ? _Phase.busy : _Phase.idle);
    if (busy && !_still) {
      _blink.repeat(reverse: true);
    } else {
      _blink.stop();
      _blink.value = 0;
    }
  }

  bool get _newPasswordReady =>
      SignInDialog.longEnough(_password.text) &&
      SignInDialog.mixed(_password.text) &&
      _confirm.text == _password.text;

  /// The mail's code: digits only, six or more (the server sets the length).
  bool get _codeReady => RegExp(r'^[0-9]{6,10}$').hasMatch(_code.text.trim());

  bool get _ready {
    final email = _email.text.trim();
    return switch (_mode) {
      _Mode.signIn => email.isNotEmpty && _password.text.isNotEmpty,
      _Mode.signUp => SignInDialog.emailLooksRight(email) && _newPasswordReady,
      _Mode.reset when !_mailSent => SignInDialog.emailLooksRight(email),
      _Mode.reset => (_verified || _codeReady) && _newPasswordReady,
      _Mode.link => false,
    };
  }

  void _to(_Mode mode) => setState(() {
    _mode = mode;
    _mailSent = false;
    _verified = false;
    _phase = _Phase.idle;
    _message = null;
    _refusedField = null;
    _confirm.clear();
    _code.clear();
    // The reset's new password is typed fresh, not the forgotten one.
    if (mode == _Mode.reset) _password.clear();
  });

  void _refuse(String message, _Field field) {
    if (!mounted) return;
    _blink.stop();
    setState(() {
      _phase = _Phase.refused;
      _message = message;
      _refusedField = field;
    });
    if (!_still) _shake.forward(from: 0);
  }

  /// One click: closes in 80ms, [between] runs while it is shut, opens.
  Future<void> _click({VoidCallback? between, int openMs = 160}) async {
    if (_still) {
      between?.call();
      return;
    }
    _shutter.duration = const Duration(milliseconds: 80);
    await _shutter.forward(from: 0);
    if (!mounted) return;
    between?.call();
    _shutter.duration = Duration(milliseconds: openMs);
    await _shutter.reverse();
  }

  /// Signed in: one click, SAVED for a moment, then the window flies into
  /// the sync control and closes.
  Future<void> _signedIn() async {
    _blink.stop();
    setState(() => _phase = _Phase.saved);
    await _click();
    if (!mounted) return;
    await Future<void>.delayed(
      _still ? AppMotion.slide : const Duration(milliseconds: 280),
    );
    if (!mounted) return;
    if (!_still && widget.flyTo != null) await _fly.forward();
    if (mounted) Navigator.of(context).pop(true);
  }

  Future<void> _mail() async {
    _blink.stop();
    setState(() => _phase = _Phase.sent);
    await _click(
      between: () => setState(() {
        _mailSent = true;
        // The reset's new password starts empty behind the shutter.
        if (_mode == _Mode.reset) {
          _password.clear();
          _confirm.clear();
        }
      }),
      openMs: 200,
    );
  }

  Future<void> _submit() async {
    if (_phase == _Phase.busy || _phase == _Phase.saved || !_ready) return;
    if (_mode == _Mode.reset) return _mailSent ? _savePassword() : _askReset();
    final email = _email.text.trim();
    final password = _password.text;
    _setBusy(true);
    try {
      final response = _signUp
          ? await widget.auth.signUp(email: email, password: password)
          : await widget.auth.signInWithPassword(
              email: email,
              password: password,
            );
      if (!mounted) return;
      if (response.session != null) {
        await _signedIn();
      } else {
        await _mail();
      }
    } on AuthException catch (e) {
      final (message, field) = _refusalOf(
        e,
        fallback: _signUp ? '계정을 만들지 못했습니다' : '로그인하지 못했습니다',
      );
      _refuse(message, field);
    } on Exception {
      _refuse('서버에 연결하지 못했습니다', _Field.none);
    } finally {
      if (mounted && _phase == _Phase.busy) _setBusy(false);
    }
  }

  /// Reset, first step: the server mails a code (and a link) to [_email].
  Future<void> _askReset() async {
    _setBusy(true);
    try {
      await widget.auth.resetPasswordForEmail(_email.text.trim());
      if (!mounted) return;
      await _mail();
    } on AuthException catch (e) {
      final (message, field) = _refusalOf(e, fallback: '메일을 보내지 못했습니다');
      _refuse(message, field);
    } on Exception {
      _refuse('서버에 연결하지 못했습니다', _Field.none);
    } finally {
      if (mounted && _phase == _Phase.busy) _setBusy(false);
    }
  }

  /// Reset, second step: the code signs the user in, then the new password
  /// is saved. A code already accepted is not sent again.
  Future<void> _savePassword() async {
    _setBusy(true);
    try {
      if (!_verified) {
        await widget.auth.verifyOTP(
          type: OtpType.recovery,
          email: _email.text.trim(),
          token: _code.text.trim(),
        );
        _verified = true;
      }
      await widget.auth.updateUser(UserAttributes(password: _password.text));
      if (!mounted) return;
      await _signedIn();
    } on AuthException catch (e) {
      final (message, field) = _refusalOf(e, fallback: '비밀번호를 바꾸지 못했습니다');
      _refuse(message, field);
    } on Exception {
      _refuse('서버에 연결하지 못했습니다', _Field.none);
    } finally {
      if (mounted && _phase == _Phase.busy) _setBusy(false);
    }
  }

  Future<void> _resend() async {
    if (_phase == _Phase.busy) return;
    _setBusy(true);
    try {
      if (_mode == _Mode.reset) {
        await widget.auth.resetPasswordForEmail(_email.text.trim());
        _verified = false;
        _code.clear();
      } else {
        await widget.auth.resend(
          type: OtpType.signup,
          email: _email.text.trim(),
        );
      }
      if (!mounted) return;
      await _mail();
    } on AuthException catch (e) {
      final (message, _) = _refusalOf(e, fallback: '메일을 보내지 못했습니다');
      if (mounted) setState(() => _message = message);
    } on Exception {
      if (mounted) setState(() => _message = '서버에 연결하지 못했습니다');
    } finally {
      if (mounted && _phase == _Phase.busy) {
        _blink.stop();
        setState(() => _phase = _Phase.sent);
      }
    }
  }

  Future<void> _google() async {
    final google = widget.google;
    if (google == null || _phase == _Phase.busy || _phase == _Phase.saved) {
      return;
    }
    final attempt = ++_googleTry;
    bool current() => mounted && attempt == _googleTry;
    setState(() {
      _googleStep = GoogleStep.choose;
      _linked = false;
      _message = null;
      _refusedField = null;
    });
    _setBusy(true);
    try {
      final signedIn = await google.signIn(
        onStep: (step) {
          if (current()) setState(() => _googleStep = step);
        },
        link: _mode == _Mode.link,
      );
      if (!current()) return;
      if (!signedIn) return _relax();
      await _lockOn();
      if (current()) await _signedIn();
    } on AuthException catch (e) {
      if (!current()) return;
      _relax();
      final (message, _) = _refusalOf(
        e,
        fallback: _mode == _Mode.link
            ? 'Google 계정을 연결하지 못했습니다'
            : 'Google로 로그인하지 못했습니다',
      );
      _refuse(message, _Field.none);
    } on Exception {
      if (!current()) return;
      _relax();
      _refuse(
        _mode == _Mode.link ? 'Google 계정을 연결하지 못했습니다' : 'Google로 로그인하지 못했습니다',
        _Field.none,
      );
    }
  }

  /// Backed out or failed: the form returns.
  void _relax() {
    if (!mounted) return;
    _setBusy(false);
    setState(() {
      _googleStep = null;
      _linked = false;
    });
  }

  /// The session is there: the corners snap in green, with the icon's
  /// frame inside.
  Future<void> _lockOn() async {
    _blink
      ..stop()
      ..value = 0;
    setState(() {
      _googleStep = GoogleStep.confirm;
      _linked = true;
    });
    if (_still) return;
    // Long enough for the account icon to come fully into focus.
    await Future.wait([
      _lock.forward(from: 0),
      Future<void>.delayed(AppMotion.slide),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final busy = _phase == _Phase.busy || _phase == _Phase.saved;
    final window = Container(
      decoration: BoxDecoration(
        color: AppColors.recess,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: AppColors.line),
        boxShadow: const [
          BoxShadow(
            color: AppColors.scrim,
            blurRadius: 48,
            offset: Offset(0, 20),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _head(),
          const Divider(height: 1),
          _viewfinder(busy),
          _footer(busy),
        ],
      ),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      constraints: const BoxConstraints(maxWidth: SignInDialog.width),
      child: SingleChildScrollView(child: _flying(window)),
    );
  }

  /// The window shrinking into [SignInDialog.flyTo] once signed in.
  Widget _flying(Widget window) => AnimatedBuilder(
    animation: _fly,
    child: window,
    builder: (context, child) {
      final to = widget.flyTo;
      final t = AppMotion.swing.transform(_fly.value);
      if (to == null || t == 0) return child!;
      final box = context.findRenderObject() as RenderBox?;
      final from = box != null && box.hasSize
          ? box.localToGlobal(box.size.center(Offset.zero))
          : to.center;
      return Opacity(
        opacity: 1 - 0.6 * t,
        child: Transform.translate(
          offset: (to.center - from) * t,
          child: Transform.scale(scale: 1 - 0.88 * t, child: child),
        ),
      );
    },
  );

  Widget _head() {
    final lampColor = switch (_phase) {
      _Phase.busy || _Phase.refused => AppColors.accent,
      _Phase.saved || _Phase.sent => AppColors.success,
      _Phase.idle => AppColors.textMuted,
    };
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          const SizedBox(width: AppSpacing.lg),
          Text(
            switch (_mode) {
              _Mode.link => 'LINK',
              _ when _linking => 'GOOGLE',
              _Mode.signIn => 'SIGN IN',
              _Mode.signUp => 'SIGN UP',
              _Mode.reset => _ownEmail ? 'PASSWORD' : 'RESET',
            },
            style: const TextStyle(
              fontFamily: AppType.dialFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              color: AppColors.text,
            ),
          ),
          const Spacer(),
          FadeTransition(
            opacity: Tween(begin: 1.0, end: 0.35).animate(_blink),
            child: Semantics(
              label: '상태 표시등',
              child: AnimatedContainer(
                key: SignInDialog.lampKey,
                duration: AppMotion.of(context, AppMotion.fade),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: lampColor,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
          AppIconButton(
            label: '닫기',
            onPressed: () => Navigator.of(context).pop(false),
            icon: const Icon(AppIcons.x, size: 16),
          ),
        ],
      ),
    );
  }

  String get _readout => switch (_phase) {
    _ when _linked => 'LINKED',
    _Phase.busy when _linking => 'LINKING',
    _Phase.busy => 'WRITING',
    _Phase.saved => 'SAVED',
    _Phase.sent => 'MAIL SENT',
    _Phase.refused => 'ERROR',
    _Phase.idle => _mailSent ? 'MAIL SENT' : 'READY',
  };

  Widget _viewfinder(bool busy) {
    final refused = _phase == _Phase.refused;
    final readColor = switch (_phase) {
      _Phase.busy || _Phase.refused => AppColors.accent,
      _Phase.saved || _Phase.sent => AppColors.success,
      _Phase.idle => _mailSent ? AppColors.success : AppColors.text,
    };
    const label = TextStyle(
      fontFamily: AppType.dialFamily,
      fontSize: 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 1.6,
      color: AppColors.textMuted,
    );
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Text(
                _linking
                    ? 'GOOGLE ACCOUNT'
                    : switch (_mode) {
                        _Mode.signIn => 'ACCOUNT',
                        _Mode.signUp => 'NEW ACCOUNT',
                        _Mode.reset => 'PASSWORD',
                        _Mode.link => 'GOOGLE ACCOUNT',
                      },
                style: label,
              ),
              const Spacer(),
              Text(
                _readout,
                style: label.copyWith(
                  fontWeight: FontWeight.w700,
                  color: readColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          // A change of view comes into focus in place.
          AnimatedSize(
            duration: AppMotion.of(context, AppMotion.move),
            curve: AppMotion.ease,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: AppMotion.of(context, AppMotion.fade),
              transitionBuilder: (child, animation) =>
                  _focusIn(animation, child),
              child: switch ((_mode, _mailSent)) {
                _ when _linking => KeyedSubtree(
                  key: const ValueKey('google'),
                  child: _linkSteps(),
                ),
                (_Mode.link, _) => KeyedSubtree(
                  key: const ValueKey('link'),
                  child: _linkView(busy),
                ),
                (_Mode.reset, true) => KeyedSubtree(
                  key: const ValueKey('code'),
                  child: _codeView(busy),
                ),
                (_Mode.reset, false) => KeyedSubtree(
                  key: const ValueKey('reset'),
                  child: _resetView(busy),
                ),
                (_, true) => KeyedSubtree(
                  key: const ValueKey('mail'),
                  child: _mailView(),
                ),
                _ => KeyedSubtree(
                  key: const ValueKey('form'),
                  child: _form(busy),
                ),
              },
            ),
          ),
        ],
      ),
    );
    return Stack(
      children: [
        content,
        // Corner marks of a viewfinder; red when something was refused.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: Listenable.merge([_power, _lock]),
              builder: (context, _) {
                final t = AppMotion.ease.transform(
                  ((_power.value * 460 - 260) / 200).clamp(0.0, 1.0),
                );
                // The lock dips the marks in once and lets them settle.
                final inset =
                    _Corners.rest -
                    _Corners.lockDip * math.sin(math.pi * _lock.value);
                return Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: 1.06 - 0.06 * t,
                    child: CustomPaint(
                      painter: _Corners(
                        refused
                            ? AppColors.accent
                            : _linked
                            ? AppColors.success
                            : _linking
                            ? AppColors.text
                            : AppColors.textMuted,
                        inset: inset,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        // The shutter, over the viewfinder only.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              key: SignInDialog.shutterKey,
              animation: _shutter,
              builder: (context, _) => Column(
                children: [
                  for (final top in [true, false])
                    Expanded(
                      child: Align(
                        alignment: top
                            ? Alignment.topCenter
                            : Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: _shutter.value,
                          widthFactor: 1,
                          child: const ColoredBox(color: Colors.black),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        // Powering on: dark lifting and one line running down, once.
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _power,
              builder: (context, _) {
                final t = (_power.value * 460 / 300).clamp(0.0, 1.0);
                if (t == 1) return const SizedBox.shrink();
                return LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      Positioned.fill(
                        child: ColoredBox(
                          color: AppColors.recess.withValues(
                            alpha: 0.88 * (1 - AppMotion.ease.transform(t)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: box.maxHeight * AppMotion.ease.transform(t),
                        height: 2,
                        child: ColoredBox(
                          color: AppColors.text.withValues(
                            alpha: 0.45 * (1 - t),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// In from a 4px blur, fading: a view coming into focus.
  Widget _focusIn(Animation<double> animation, Widget child) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final left = 1 - AppMotion.ease.transform(animation.value);
      return Opacity(
        opacity: 1 - left,
        child: left == 0
            ? child
            : ImageFiltered(
                imageFilter: ImageFilter.blur(
                  sigmaX: 2 * left,
                  sigmaY: 2 * left,
                ),
                child: child,
              ),
      );
    },
  );

  Widget _form(bool busy) {
    final email = _email.text.trim();
    final emailOk = SignInDialog.emailLooksRight(email);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.google != null) ...[_googleButton(busy), _orEmail()],
        _shaking(
          _Field.email,
          _input(
            key: SignInDialog.emailKey,
            label: '이메일',
            controller: _email,
            enabled: !busy,
            keyboard: TextInputType.emailAddress,
            hints: const [AutofillHints.email],
            state: _refusedField == _Field.email
                ? false
                : _signUp && email.isNotEmpty
                ? emailOk
                : null,
          ),
        ),
        if (_refusedField == _Field.email)
          _hint(_message!, false)
        else if (_signUp && email.isNotEmpty)
          _hint(
            emailOk ? '사용할 수 있는 형식입니다' : '이메일 형식이 아닙니다 (예: name@example.com)',
            emailOk,
          ),
        const SizedBox(height: AppSpacing.md),
        _shaking(
          _Field.password,
          _input(
            key: SignInDialog.passwordKey,
            label: '비밀번호',
            controller: _password,
            enabled: !busy,
            obscure: !_shown,
            hints: [
              _signUp ? AutofillHints.newPassword : AutofillHints.password,
            ],
            state: _refusedField == _Field.password ? false : null,
            eye: true,
            onSubmitted: _signUp ? null : _submit,
          ),
        ),
        if (_refusedField == _Field.password) _hint(_message!, false),
        // Sign-in: the way to a reset, under the password. (The board put it
        // at the foot's left; at 360 wide it pushed the buttons to a second
        // line.)
        if (_mode == _Mode.signIn)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: busy ? null : () => _to(_Mode.reset),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textMuted,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                minimumSize: const Size(0, AppControl.touchMin),
                textStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  decoration: TextDecoration.underline,
                ),
              ),
              child: const Text('비밀번호를 잊었을 때'),
            ),
          ),
        // Sign-up: the rules, ticked as they are met, and the confirm field.
        AnimatedSize(
          duration: AppMotion.of(context, AppMotion.move),
          curve: AppMotion.ease,
          alignment: Alignment.topCenter,
          child: !_signUp
              ? const SizedBox(width: double.infinity)
              : _rulesAndConfirm(busy),
        ),
        if (_refusedField == _Field.none && _message != null)
          _hint(_message!, false),
      ],
    );
  }

  /// L1: the large Google button on top of the form, Google's own dark
  /// button (B1).
  Widget _googleButton(bool busy) => GoogleSignInButton(
    key: SignInDialog.googleKey,
    label: _signUp ? 'Google로 가입' : 'Google로 계속',
    onPressed: busy ? null : _google,
  );

  Widget _orEmail() => const Padding(
    padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
    child: Row(
      spacing: AppSpacing.sm,
      children: [
        Expanded(child: Divider(height: 1)),
        Text(
          '또는 이메일',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        Expanded(child: Divider(height: 1)),
      ],
    ),
  );

  /// Linking with Google: the trip out to Google and back, then signed in.
  Widget _linkSteps() => _Handoff(
    key: SignInDialog.linkStepsKey,
    step: _googleStep ?? GoogleStep.choose,
    linked: _linked,
    adding: _mode == _Mode.link,
  );

  /// Adding Google: whose account it is, and Google's button.
  Widget _linkView(bool busy) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.md,
    children: [
      Row(
        spacing: AppSpacing.sm,
        children: [
          const Icon(AppIcons.userCircle, size: 20, color: AppColors.textMuted),
          Expanded(
            child: Text(
              widget.auth.currentUser?.email ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: AppColors.text),
            ),
          ),
        ],
      ),
      GoogleSignInButton(
        key: SignInDialog.googleKey,
        label: 'Google로 계속',
        onPressed: busy ? null : _google,
      ),
      if (_message != null) _hint(_message!, false),
    ],
  );

  /// The password rules, ticked as they are met, and the confirm field: for
  /// a new account and for a new password.
  Widget _rulesAndConfirm(bool busy) {
    final pw = _password.text;
    final confirm = _confirm.text;
    final confirmOk = confirm.isNotEmpty && confirm == pw;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.md,
          children: [
            _rule('${SignInDialog.minLength}자 이상', SignInDialog.longEnough(pw)),
            _rule('영문·한글과 숫자 포함', SignInDialog.mixed(pw)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _input(
          key: SignInDialog.confirmKey,
          label: '비밀번호 확인',
          controller: _confirm,
          enabled: !busy,
          obscure: !_shown,
          hints: const [AutofillHints.newPassword],
          state: confirm.isEmpty ? null : confirmOk,
          onSubmitted: _submit,
        ),
        if (confirm.isNotEmpty)
          _hint(confirmOk ? '비밀번호가 일치합니다' : '비밀번호가 일치하지 않습니다', confirmOk),
      ],
    );
  }

  /// Reset, first step: the email the reset mail goes to.
  Widget _resetView(bool busy) {
    final email = _email.text.trim();
    final emailOk = SignInDialog.emailLooksRight(email);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _shaking(
          _Field.email,
          _input(
            key: SignInDialog.emailKey,
            label: '이메일',
            controller: _email,
            enabled: !busy && !_ownEmail,
            keyboard: TextInputType.emailAddress,
            hints: const [AutofillHints.email],
            state: _refusedField == _Field.email
                ? false
                : email.isNotEmpty
                ? emailOk
                : null,
            onSubmitted: _submit,
          ),
        ),
        if (_refusedField == _Field.email)
          _hint(_message!, false)
        else if (email.isNotEmpty && !emailOk)
          _hint('이메일 형식이 아닙니다 (예: name@example.com)', false),
        if (_refusedField == _Field.none && _message != null)
          _hint(_message!, false),
      ],
    );
  }

  /// Reset, second step: the mail's code and the new password.
  Widget _codeView(bool busy) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        liveRegion: true,
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: _email.text.trim(),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const TextSpan(text: ' 주소로 보낸 메일의 인증 코드와 새 비밀번호를 입력하세요.'),
            ],
          ),
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      if (!_verified) ...[
        _shaking(
          _Field.code,
          _input(
            key: SignInDialog.codeKey,
            label: '인증 코드',
            controller: _code,
            enabled: !busy,
            keyboard: TextInputType.number,
            hints: const [AutofillHints.oneTimeCode],
            state: _refusedField == _Field.code ? false : null,
          ),
        ),
        if (_refusedField == _Field.code) _hint(_message!, false),
        const SizedBox(height: AppSpacing.md),
      ],
      _shaking(
        _Field.password,
        _input(
          key: SignInDialog.passwordKey,
          label: '새 비밀번호',
          controller: _password,
          enabled: !busy,
          obscure: !_shown,
          hints: const [AutofillHints.newPassword],
          state: _refusedField == _Field.password ? false : null,
          eye: true,
        ),
      ),
      if (_refusedField == _Field.password) _hint(_message!, false),
      _rulesAndConfirm(busy),
      if (_refusedField == _Field.none && _message != null)
        _hint(_message!, false),
    ],
  );

  Widget _mailView() => Semantics(
    liveRegion: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.sm,
      children: [
        const Text(
          'CHECK MAIL',
          style: TextStyle(
            fontFamily: AppType.dialFamily,
            fontSize: 30,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.6,
            color: AppColors.success,
          ),
        ),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: _email.text.trim(),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
              const TextSpan(text: ' 주소로 확인 메일을 보냈습니다. 메일의 링크를 누른 뒤 로그인하세요.'),
            ],
          ),
          style: const TextStyle(fontSize: 14, height: 1.5),
        ),
        if (_message case final message?) _hint(message, false),
      ],
    ),
  );

  Widget _footer(bool busy) {
    if (_linking) {
      // Once Google has answered, the server is checking the account and
      // that cannot be called back.
      return _buttons(
        '취소',
        _googleStep == GoogleStep.choose ? _cancelGoogle : null,
        _linked ? _doneWord : '연결 중',
        null,
      );
    }
    void close() => Navigator.of(context).pop(false);
    // Adding Google: its button is the only action, so just a way out.
    if (_mode == _Mode.link) return _buttons('닫기', close, null, null);
    VoidCallback? go(_Mode mode) => busy ? null : () => _to(mode);
    final (String secondary, VoidCallback? onSecondary) = switch (_mode) {
      _ when _mailSent => ('메일 다시 보내기', busy ? null : _resend),
      _Mode.signIn => ('계정 만들기', go(_Mode.signUp)),
      _Mode.reset when _ownEmail => ('닫기', busy ? null : close),
      _Mode.signUp || _Mode.reset || _Mode.link => ('로그인으로', go(_Mode.signIn)),
    };
    final String primary;
    final VoidCallback? onPrimary;
    if (_mailSent && _mode == _Mode.signUp) {
      primary = '로그인으로';
      onPrimary = go(_Mode.signIn);
    } else {
      primary = switch (_phase) {
        _Phase.busy => switch (_mode) {
          _Mode.signIn => '로그인 중',
          _Mode.reset when _mailSent => '바꾸는 중',
          _ => '보내는 중',
        },
        _Phase.saved => _doneWord,
        _ => switch (_mode) {
          _Mode.signIn => '로그인',
          _Mode.signUp => '계정 만들기',
          _Mode.reset when _mailSent && _ownEmail => '비밀번호 만들기',
          _Mode.reset when _mailSent => '비밀번호 바꾸기',
          _Mode.reset || _Mode.link => '메일 보내기',
        },
      };
      // Stays lit while busy so the word reads; _submit ignores presses.
      onPrimary = _ready || busy ? _submit : null;
    }
    return _buttons(secondary, onSecondary, primary, onPrimary);
  }

  /// The button's word once it worked.
  String get _doneWord => switch (widget.purpose) {
    SignInPurpose.signIn => '로그인됨',
    SignInPurpose.linkGoogle => '연결됨',
    SignInPurpose.setPassword => '저장됨',
  };

  /// Backs out of a Google sign-in that went to the browser; the phone's
  /// chooser is closed by Google's own back. A late answer to it is ignored.
  void _cancelGoogle() {
    _googleTry++;
    widget.google?.cancel();
    _relax();
  }

  /// [primary] null leaves only the secondary button.
  Widget _buttons(
    String secondary,
    VoidCallback? onSecondary,
    String? primary,
    VoidCallback? onPrimary,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: ActionRow(
        children: [
          OutlinedButton(
            style: _tall,
            onPressed: onSecondary,
            child: Text(secondary),
          ),
          if (primary != null)
            FilledButton(
              style: _tall,
              onPressed: onPrimary,
              // A new word (로그인 → 로그인됨) rolls up into place.
              child: RollSwitcher(
                alignment: Alignment.center,
                hug: true,
                child: Text(primary, key: ValueKey(primary)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _shaking(_Field field, Widget child) => AnimatedBuilder(
    animation: _shake,
    child: child,
    builder: (context, child) => Transform.translate(
      offset: Offset(_refusedField == field ? shakeOffset(_shake.value) : 0, 0),
      child: child,
    ),
  );

  /// A field. [state]: null plain, true right (green edge), false wrong (red).
  Widget _input({
    required Key key,
    required String label,
    required TextEditingController controller,
    required bool enabled,
    required List<String> hints,
    bool? state,
    bool obscure = false,
    bool eye = false,
    TextInputType? keyboard,
    VoidCallback? onSubmitted,
  }) {
    final edge = switch (state) {
      true => AppColors.success,
      false => AppColors.chip,
      null => null,
    };
    OutlineInputBorder? border(Color? color) => color == null
        ? null
        : OutlineInputBorder(
            borderRadius: const BorderRadius.all(Radius.circular(AppRadius.md)),
            borderSide: BorderSide(color: color),
          );
    return TextField(
      key: key,
      controller: controller,
      enabled: enabled,
      obscureText: obscure,
      keyboardType: keyboard,
      autofillHints: hints,
      textInputAction: onSubmitted == null
          ? TextInputAction.next
          : TextInputAction.done,
      onSubmitted: onSubmitted == null ? null : (_) => onSubmitted(),
      decoration: InputDecoration(
        labelText: label,
        enabledBorder: border(edge),
        focusedBorder: border(edge),
        suffixIcon: !eye
            ? null
            : IconButton(
                tooltip: _shown ? '비밀번호 숨기기' : '비밀번호 보기',
                onPressed: () => setState(() => _shown = !_shown),
                icon: Icon(
                  _shown ? AppIcons.eyeSlash : AppIcons.eye,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ),
      ),
    );
  }

  Widget _hint(String text, bool ok) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xs),
    child: Semantics(
      liveRegion: true,
      child: Reveal(
        key: ValueKey(text),
        blur: true,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: ok ? AppColors.success : AppColors.accent,
          ),
        ),
      ),
    ),
  );

  Widget _rule(String text, bool met) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: AppSpacing.xs,
    children: [
      AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.fade),
        child: met
            ? const Icon(
                AppIcons.check,
                key: ValueKey(true),
                size: 12,
                color: AppColors.success,
              )
            : Container(
                key: const ValueKey(false),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.faint, width: 1.5),
                ),
              ),
      ),
      AnimatedDefaultTextStyle(
        duration: AppMotion.of(context, AppMotion.fade),
        // Keeps the theme's font; only the size and colour change.
        style: DefaultTextStyle.of(context).style.copyWith(
          fontSize: 12,
          color: met ? AppColors.success : AppColors.textDim,
        ),
        child: Text(text),
      ),
    ],
  );
}

enum _Field { email, password, code, none }

/// What the server's refusal means, in plain Korean, and which field it is
/// about. The server's own words are English.
(String, _Field) _refusalOf(
  AuthException e, {
  String fallback = '요청을 처리하지 못했습니다',
}) => switch (e.code) {
  'invalid_credentials' => ('이메일 또는 비밀번호가 맞지 않습니다', _Field.password),
  'user_already_exists' || 'email_exists' => ('이미 가입한 이메일입니다', _Field.email),
  'weak_password' => ('비밀번호가 너무 약합니다. 규칙을 확인하세요', _Field.password),
  'email_not_confirmed' => ('메일의 링크를 누른 뒤 로그인하세요', _Field.email),
  'over_email_send_rate_limit' ||
  'over_request_rate_limit' => ('잠시 뒤 다시 시도하세요', _Field.none),
  'email_address_invalid' => ('이메일 형식이 아닙니다', _Field.email),
  'otp_expired' => ('인증 코드가 맞지 않거나 유효 시간이 지났습니다. 메일을 다시 보내세요', _Field.code),
  'same_password' => ('이전과 다른 비밀번호를 입력하세요', _Field.password),
  'user_not_found' => ('가입하지 않은 이메일입니다', _Field.email),
  'identity_already_exists' => (
    '이 Google 계정은 이미 다른 계정에 연결되어 있습니다',
    _Field.none,
  ),
  'manual_linking_disabled' => ('서버에서 계정 연결이 비활성화되어 있습니다', _Field.none),
  _ => ('$fallback (${e.code ?? e.statusCode ?? '알 수 없음'})', _Field.none),
};

/// The four corner marks of a viewfinder.
class _Corners extends CustomPainter {
  const _Corners(this.color, {this.inset = rest});

  final Color color;
  final double inset;

  /// The marks at rest and the lock's dip.
  static const rest = 8.0, lockDip = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 12.0;
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final (x, y, dx, dy) in [
      (inset, inset, 1.0, 1.0),
      (size.width - inset, inset, -1.0, 1.0),
      (inset, size.height - inset, 1.0, -1.0),
      (size.width - inset, size.height - inset, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y + dy * arm)
          ..lineTo(x, y)
          ..lineTo(x + dx * arm, y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.color != color || old.inset != inset;
}

/// Both buttons are a full touch target tall.
final _tall = ButtonStyle(
  minimumSize: WidgetStateProperty.all(const Size(0, AppControl.touchMin)),
);

/// Where a Google sign-in is, drawn as the account coming into focus
/// (G5 with the account icon, M2; Google's logo may not stand alone outside
/// its button). While the person signs in at Google the icon is soft and the
/// corner marks around it hunt for focus; once Google sends them back it
/// sharpens part way and the marks close in; signed in, it is sharp and the
/// marks snap in once and turn green.
class _Handoff extends StatefulWidget {
  const _Handoff({
    super.key,
    required this.step,
    required this.linked,
    this.adding = false,
  });

  final GoogleStep step;
  final bool linked;

  /// Google is being added to the account signed in, not signing in.
  final bool adding;

  /// The side of the focus frame around the mark.
  static const frame = 96.0;

  @override
  State<_Handoff> createState() => _HandoffState();
}

/// How the mark looks at one moment: blur sigma, opacity, frame scale.
typedef _Focus = ({double blur, double opacity, double scale});

class _HandoffState extends State<_Handoff> with TickerProviderStateMixin {
  /// Hunting for focus at Google: from soft and wide to less soft, and back.
  late final _hunt = AnimationController(
    vsync: this,
    duration: AppMotion.slide * 3,
  );

  /// Easing from the look before a step to the look of the new step.
  late final _settle = AnimationController(
    vsync: this,
    duration: AppMotion.slide,
    value: 1,
  );

  /// Signed in: the frame snaps in once and settles.
  late final _lock = AnimationController(vsync: this, duration: AppMotion.move);

  /// The look the mark had when the step changed.
  _Focus? _from;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncHunt();
  }

  @override
  void didUpdateWidget(_Handoff old) {
    super.didUpdateWidget(old);
    if (old.step == widget.step && old.linked == widget.linked) return;
    _from = _shown(old.step, old.linked);
    _syncHunt();
    if (AppMotion.reduced(context)) {
      _settle.value = 1;
      return;
    }
    _settle.forward(from: 0);
    if (widget.linked && !old.linked) _lock.forward(from: 0);
  }

  void _syncHunt() {
    final hunting =
        !widget.linked &&
        widget.step == GoogleStep.choose &&
        !AppMotion.reduced(context);
    if (!hunting) {
      _hunt.stop();
    } else if (!_hunt.isAnimating) {
      _hunt.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _hunt.dispose();
    _settle.dispose();
    _lock.dispose();
    super.dispose();
  }

  /// The resting look of a step; at Google it follows the hunt.
  _Focus _target(GoogleStep step, bool linked) {
    if (linked) return (blur: 0, opacity: 1, scale: 1);
    if (step == GoogleStep.confirm) return (blur: 2, opacity: .85, scale: .96);
    final t = Curves.easeInOut.transform(_hunt.value);
    return (
      blur: _lerp(6, 3, t),
      opacity: _lerp(.6, .75, t),
      scale: _lerp(1, .9, t),
    );
  }

  /// What is on screen for a step, on the way from the previous look.
  _Focus _shown(GoogleStep step, bool linked) {
    final to = _target(step, linked);
    final from = _from;
    if (from == null || _settle.value >= 1) return to;
    final t = AppMotion.ease.transform(_settle.value);
    return (
      blur: _lerp(from.blur, to.blur, t),
      opacity: _lerp(from.opacity, to.opacity, t),
      scale: _lerp(from.scale, to.scale, t),
    );
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    final back = widget.step == GoogleStep.confirm;
    final (title, note) = switch ((widget.linked, back)) {
      (true, _) when widget.adding => ('계정 연결됨', '이제 Google로도 로그인할 수 있습니다'),
      (true, _) => ('로그인됨', '동기화를 이어갑니다'),
      (_, true) => ('계정 확인 중', 'Google에서 돌아왔습니다'),
      _ => ('Google에서 로그인하세요', '끝나면 이 창으로 돌아옵니다'),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      label: title,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: _Handoff.frame,
            child: AnimatedBuilder(
              animation: Listenable.merge([_hunt, _settle, _lock]),
              builder: (context, _) {
                final look = _shown(widget.step, widget.linked);
                final dip = 1 - 0.06 * math.sin(math.pi * _lock.value);
                return Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: Transform.scale(
                        scale: look.scale * dip,
                        child: CustomPaint(
                          painter: _Corners(
                            widget.linked
                                ? AppColors.success
                                : AppColors.accent,
                            inset: 0,
                          ),
                        ),
                      ),
                    ),
                    Opacity(
                      opacity: look.opacity,
                      child: ImageFiltered(
                        enabled: look.blur > 0.05,
                        imageFilter: ImageFilter.blur(
                          sigmaX: look.blur,
                          sigmaY: look.blur,
                        ),
                        child: const Icon(
                          AppIcons.userCircle,
                          size: 38,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AnimatedSwitcher(
            duration: AppMotion.of(context, AppMotion.fade),
            child: Column(
              key: ValueKey(title),
              mainAxisSize: MainAxisSize.min,
              spacing: AppSpacing.xs,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
                Text(
                  note,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textDim,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
