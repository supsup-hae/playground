import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Google sign-in values from `--dart-define` (no secrets: client ids are
/// public). Empty means Google sign-in is not set up and its button hides.
abstract final class GoogleConfig {
  /// The OAuth web client id registered with the Supabase Google provider.
  /// Android asks for an ID token for it.
  static const serverClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  static bool get isConfigured => serverClientId.isNotEmpty;

  /// Where the browser comes back to the Mac app after Google
  /// (`CFBundleURLTypes` in `macos/Runner/Info.plist`). It must also be in
  /// Supabase's redirect URL list.
  static const macRedirect = 'dev.supsuphae.recipeslotmanager://login-callback';

  /// Read-only Drive access, asked for only when a Drive folder is added.
  static const driveScope = 'https://www.googleapis.com/auth/drive.readonly';
}

/// Where a Google sign-in is.
enum GoogleStep {
  /// The account chooser (phone) or the browser (Mac) is open.
  choose,

  /// Google answered; the account is being checked with the server.
  confirm,
}

/// A Google sign-in that ends with a Supabase session.
abstract interface class GoogleSignInFlow {
  /// Signs in. [onStep] tells where it is. True once signed in, false when
  /// the person backed out; anything else throws ([AuthException] when the
  /// server refused).
  Future<bool> signIn({void Function(GoogleStep step)? onStep});

  /// Stops waiting for a sign-in that went to the browser.
  void cancel();
}

/// The flow for this platform, or null when Google is not set up or the
/// platform has none.
GoogleSignInFlow? googleSignInFor(GoTrueClient auth) {
  if (!GoogleConfig.isConfigured) return null;
  if (Platform.isAndroid) return NativeGoogleSignIn(auth);
  if (Platform.isMacOS) return BrowserGoogleSignIn(auth);
  return null;
}

/// Android: Google's own account chooser gives an ID token, which Supabase
/// takes as a sign-in.
class NativeGoogleSignIn implements GoogleSignInFlow {
  NativeGoogleSignIn(this._auth);

  final GoTrueClient _auth;
  static Future<void>? _ready;

  static Future<void> ready() => _ready ??= GoogleSignIn.instance.initialize(
    serverClientId: GoogleConfig.serverClientId,
  );

  @override
  Future<bool> signIn({void Function(GoogleStep step)? onStep}) async {
    await ready();
    onStep?.call(GoogleStep.choose);
    final GoogleSignInAccount account;
    try {
      account = await GoogleSignIn.instance.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return false;
      }
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) {
      throw const AuthException('Google ID 토큰이 없습니다');
    }
    onStep?.call(GoogleStep.confirm);
    final response = await _auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
    return response.session != null;
  }

  @override
  void cancel() {}
}

/// Mac: Google in the browser, back through [GoogleConfig.macRedirect];
/// Supabase turns the link into a session.
class BrowserGoogleSignIn implements GoogleSignInFlow {
  BrowserGoogleSignIn(GoTrueClient auth)
    : this.using(
        events: () => auth.onAuthStateChange,
        session: () => auth.currentSession,
        open: () => auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: GoogleConfig.macRedirect,
          authScreenLaunchMode: LaunchMode.externalApplication,
        ),
      );

  /// [events] replays what happened before it is listened to (Supabase's
  /// stream does), so only what comes after the browser opened counts.
  @visibleForTesting
  BrowserGoogleSignIn.using({
    required this._events,
    required this._session,
    required this._open,
  });

  final Stream<AuthState> Function() _events;
  final Session? Function() _session;
  final Future<bool> Function() _open;
  Completer<bool>? _waiting;

  @override
  Future<bool> signIn({void Function(GoogleStep step)? onStep}) async {
    final waiting = _waiting = Completer<bool>();
    final before = _session()?.accessToken;
    // Old events and errors replay as soon as the stream is listened to;
    // they arrive before the browser has even opened and are skipped.
    var live = false;
    final events = _events().listen(
      (state) {
        final now = _session();
        if (!live ||
            state.event != AuthChangeEvent.signedIn ||
            now == null ||
            now.accessToken == before ||
            waiting.isCompleted) {
          return;
        }
        onStep?.call(GoogleStep.confirm);
        waiting.complete(true);
      },
      onError: (Object e) {
        if (live && !waiting.isCompleted) waiting.completeError(e);
      },
    );
    try {
      onStep?.call(GoogleStep.choose);
      final opened = await _open();
      live = true;
      if (!opened && !waiting.isCompleted) waiting.complete(false);
      return await waiting.future;
    } finally {
      await events.cancel();
      _waiting = null;
    }
  }

  @override
  void cancel() {
    final waiting = _waiting;
    if (waiting != null && !waiting.isCompleted) waiting.complete(false);
  }
}

/// Forgets the Google account picked on the phone (and its Drive access),
/// after signing out. Nothing to do elsewhere.
Future<void> googleSignOut() async {
  if (!GoogleConfig.isConfigured || !Platform.isAndroid) return;
  try {
    await NativeGoogleSignIn.ready();
    await GoogleSignIn.instance.signOut();
  } on Exception {
    // Signed out of the app already; Google keeping the account is harmless.
  }
}

/// A Drive token on Android from Google's own authorization; with [ask] it
/// may show Google's consent. Null when Drive is not allowed (or was
/// declined).
Future<String?> androidDriveToken({bool ask = false}) async {
  await NativeGoogleSignIn.ready();
  final client = GoogleSignIn.instance.authorizationClient;
  const scopes = [GoogleConfig.driveScope];
  try {
    final allowed =
        await client.authorizationForScopes(scopes) ??
        (ask ? await client.authorizeScopes(scopes) : null);
    return allowed?.accessToken;
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled) return null;
    rethrow;
  }
}
