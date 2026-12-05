// The Supabase and Google side of AccountService. Started on first use, so
// free users never contact either. The session is kept in Android's
// Keystore-backed encrypted storage (design §5).

import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Session;
import 'package:supabase_flutter/supabase_flutter.dart' as sb show Session;

import '../../data/services/account_service.dart';
import '../../domain/core/config.dart';

const _sessionKey = 'supabaseSession';

class _SecureSessionStorage extends LocalStorage {
  const _SecureSessionStorage();
  static const _store = FlutterSecureStorage();

  @override
  Future<void> initialize() async {}
  @override
  Future<bool> hasAccessToken() async => await accessToken() != null;
  @override
  Future<String?> accessToken() => _store.read(key: _sessionKey);
  @override
  Future<void> removePersistedSession() => _store.delete(key: _sessionKey);
  @override
  Future<void> persistSession(String persistSessionString) => _store.write(key: _sessionKey, value: persistSessionString);
}

Future<AuthGateway>? _opening;

/// The one gateway for this run of the app.
Future<AuthGateway> openSupabaseGateway() => _opening ??= _open().onError((Object e, StackTrace s) {
      _opening = null; // let the next try start again
      Error.throwWithStackTrace(e, s);
    });

Future<AuthGateway> _open() async {
  final supabase = await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
    authOptions: const FlutterAuthClientOptions(
      localStorage: _SecureSessionStorage(),
      // Codes are typed in and Google uses the account picker: no deep links.
      detectSessionInUri: false,
    ),
  );
  return SupabaseGateway(supabase.client.auth);
}

class SupabaseGateway implements AuthGateway {
  SupabaseGateway(this._auth);
  final GoTrueClient _auth;

  /// google_sign_in is initialised once, with one nonce for the run.
  Future<String>? _google;

  static Session _of(sb.Session s) => Session(userId: s.user.id, email: s.user.email ?? '', accessToken: s.accessToken);

  Future<T> _plainWords<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on AuthFailure {
      rethrow;
    } catch (e) {
      throw AuthFailure(authMessage(e));
    }
  }

  @override
  Future<void> sendCode(String email) => _plainWords(() => _auth.signInWithOtp(email: email, shouldCreateUser: true));

  @override
  Future<Session> verifyCode(String email, String code) => _plainWords(() async {
        final r = await _auth.verifyOTP(email: email, token: code, type: OtpType.email);
        final s = r.session;
        if (s == null) throw const AuthFailure('Sign-in didn’t work. Please try again.');
        return _of(s);
      });

  /// Returns the raw nonce; Google gets its SHA-256 and Supabase checks the two
  /// match, so a captured ID token can't be replayed.
  Future<String> _initGoogle() async {
    final r = Random.secure();
    final raw = base64Url.encode(List<int>.generate(32, (_) => r.nextInt(256)));
    final hash = await Sha256().hash(utf8.encode(raw));
    final hex = hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    await GoogleSignIn.instance.initialize(serverClientId: googleWebClientId, nonce: hex);
    return raw;
  }

  @override
  Future<Session?> signInWithGoogle() => _plainWords(() async {
        final String nonce;
        try {
          nonce = await (_google ??= _initGoogle());
        } catch (_) {
          _google = null; // let the next try start again
          rethrow;
        }
        final GoogleSignInAccount account;
        try {
          account = await GoogleSignIn.instance.authenticate();
        } on GoogleSignInException catch (e) {
          throw AuthFailure(googleFailureMessage(e));
        }
        final idToken = account.authentication.idToken;
        if (idToken == null) throw const AuthFailure('Google sign-in didn’t work. Please try again.');
        final r = await _auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken, nonce: nonce);
        final s = r.session;
        if (s == null) throw const AuthFailure('Sign-in didn’t work. Please try again.');
        return _of(s);
      });

  @override
  Future<Session?> session() async {
    var s = _auth.currentSession;
    if (s == null) return null;
    if (s.isExpired) {
      try {
        s = (await _auth.refreshSession()).session;
      } on AuthRetryableFetchException {
        rethrow; // offline: can't tell
      } on AuthException {
        return null; // revoked or used up
      }
    }
    return s == null ? null : _of(s);
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut(scope: SignOutScope.local);
    // So the next sign-in shows the account picker again.
    try {
      await (_google ??= _initGoogle());
      await GoogleSignIn.instance.signOut();
    } catch (_) {
      // no Google services: nothing to forget
    }
  }
}

/// Why the account picker gave no account. Android reports an app it doesn't
/// recognise (signing key not registered) as "canceled", the same as backing
/// out, so say something either way and keep Google's detail.
String googleFailureMessage(GoogleSignInException e) {
  final detail = e.description?.trim() ?? '';
  final base = e.code == GoogleSignInExceptionCode.canceled
      ? 'Not signed in. If you picked an account, Google doesn’t recognise this build of the app yet.'
      : 'Google sign-in didn’t work. Please try again.';
  return detail.isEmpty ? '$base (${e.code.name})' : '$base (${e.code.name}: $detail)';
}

/// Plain words for what Supabase Auth reports (web: account.ts authMessage).
String authMessage(Object error) {
  if (error is AuthRetryableFetchException) return unreachableMessage;
  if (error is! AuthException) return unreachableMessage;
  final text = '${error.code ?? ''} ${error.message}'.toLowerCase();
  if (error.statusCode == '429' || text.contains('rate limit') || text.contains('rate_limit')) return tooManyMessage;
  if (text.contains('not authorized') || text.contains('email_address_not_authorized')) {
    return 'We can’t email that address yet. Use Google instead.';
  }
  if (text.contains('otp_expired') || text.contains('expired or is invalid')) return 'That code is wrong or has expired.';
  if (text.contains('email_address_invalid') || text.contains('invalid format') || text.contains('validate email')) {
    return 'That doesn’t look like an email address.';
  }
  return 'Sign-in didn’t work. Please try again.';
}
