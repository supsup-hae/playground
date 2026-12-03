import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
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

  /// Where Supabase sends the Mac's sign-in window after Google; the window
  /// closes on it. It must be in Supabase's redirect URL list. The scheme is
  /// also in `CFBundleURLTypes` (`macos/Runner/Info.plist`), so a link opened
  /// elsewhere still comes back to the app.
  static const macRedirect = '$macScheme://login-callback';

  /// The address scheme the Mac's sign-in window waits for.
  static const macScheme = 'dev.supsuphae.recipeslotmanager';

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
  /// server refused). With [link] the Google account is added to the
  /// account already signed in instead (Supabase manual linking), so either
  /// way of signing in reaches the same recipes.
  Future<bool> signIn({
    void Function(GoogleStep step)? onStep,
    bool link = false,
  });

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
  Future<bool> signIn({
    void Function(GoogleStep step)? onStep,
    bool link = false,
  }) async {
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
    final response = link
        ? await _auth.linkIdentityWithIdToken(
            provider: OAuthProvider.google,
            idToken: idToken,
          )
        : await _auth.signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: idToken,
          );
    return response.session != null;
  }

  @override
  void cancel() {}
}

/// Mac: Google in the system's sign-in window (an
/// `ASWebAuthenticationSession` sheet over the app). The window closes by
/// itself once Google sends it back to [GoogleConfig.macRedirect]; the code
/// in that address is turned into a session.
class BrowserGoogleSignIn implements GoogleSignInFlow {
  BrowserGoogleSignIn(GoTrueClient auth)
    : this.using(
        signInUrl: () async => (await auth.getOAuthSignInUrl(
          provider: OAuthProvider.google,
          redirectTo: GoogleConfig.macRedirect,
        )).url,
        linkUrl: () async => (await auth.getLinkIdentityUrl(
          OAuthProvider.google,
          redirectTo: GoogleConfig.macRedirect,
        )).url,
        authenticate: (url) => FlutterWebAuth2.authenticate(
          url: url,
          callbackUrlScheme: GoogleConfig.macScheme,
        ),
        exchange: (code) => auth.exchangeCodeForSession(code),
      );

  @visibleForTesting
  BrowserGoogleSignIn.using({
    required this._signInUrl,
    required this._linkUrl,
    required this._authenticate,
    required this._exchange,
  });

  /// Google's sign-in address through Supabase.
  final Future<String> Function() _signInUrl;

  /// The same for adding Google to the account signed in.
  final Future<String> Function() _linkUrl;

  /// Opens the sign-in window at the address; the address it came back to.
  final Future<String> Function(String url) _authenticate;

  /// Turns the code Supabase sent back into a session.
  final Future<Object?> Function(String code) _exchange;

  Completer<String?>? _waiting;

  @override
  Future<bool> signIn({
    void Function(GoogleStep step)? onStep,
    bool link = false,
  }) async {
    final waiting = _waiting = Completer<String?>();
    try {
      onStep?.call(GoogleStep.choose);
      final url = await (link ? _linkUrl() : _signInUrl());
      if (waiting.isCompleted) return false;
      unawaited(
        _authenticate(url).then(
          (back) {
            if (!waiting.isCompleted) waiting.complete(back);
          },
          onError: (Object e, StackTrace stack) {
            if (waiting.isCompleted) return;
            // The person closed the window.
            if (e is PlatformException && e.code == 'CANCELED') {
              waiting.complete(null);
            } else {
              waiting.completeError(e, stack);
            }
          },
        ),
      );
      final back = await waiting.future;
      if (back == null) return false;
      final query = Uri.parse(back).queryParameters;
      if (query['error'] case final error?) {
        throw AuthException(query['error_description'] ?? error);
      }
      final code = query['code'];
      if (code == null || code.isEmpty) {
        throw const AuthException('Google 로그인 코드가 없습니다');
      }
      onStep?.call(GoogleStep.confirm);
      await _exchange(code);
      return true;
    } finally {
      if (identical(_waiting, waiting)) _waiting = null;
    }
  }

  @override
  void cancel() {
    final waiting = _waiting;
    if (waiting != null && !waiting.isCompleted) waiting.complete(null);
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

/// How the account signed in can sign in: with Google, with its email and a
/// password, or both once linked.
typedef SignInMethods = ({bool google, bool email});

/// The ways [user] can sign in, from its identities (or, before they are
/// loaded, the providers in its app metadata).
SignInMethods signInMethodsOf(User? user) {
  final providers = <String>{
    for (final identity in user?.identities ?? const <UserIdentity>[])
      identity.provider,
    if (user?.appMetadata['providers'] case final List<dynamic> list)
      for (final p in list) '$p',
    if (user?.appMetadata['provider'] case final String p) p,
  };
  return (
    google: providers.contains('google'),
    email: providers.contains('email'),
  );
}
