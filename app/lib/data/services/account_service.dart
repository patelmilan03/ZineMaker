// Pro accounts (docs/pro-accounts-payments.md §5, §6.2): sign-in with Google
// or an emailed code (off for now), and the account's Pro pass. Free users never sign
// in, so Supabase is only started once someone asks to. Port of
// web/src/app/account.ts.

import 'dart:convert';
import 'dart:io';

import '../../domain/core/config.dart';
import '../repositories/zine_repository.dart';
import 'posthog_setup.dart';
import 'pro_service.dart';

class Session {
  const Session({required this.userId, required this.email, required this.accessToken});
  final String userId;
  final String email;
  final String accessToken;
}

/// A sign-in problem, already in plain words for the screen.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
  @override
  String toString() => 'AuthFailure: $message';
}

/// The parts of Supabase Auth the app uses. Tests pass a fake.
abstract class AuthGateway {
  Future<void> sendCode(String email);
  Future<Session> verifyCode(String email, String code);

  /// Null when the person closes the account picker.
  Future<Session?> signInWithGoogle();

  /// Null means signed out for good; throws when it can't tell (offline).
  Future<Session?> session();
  Future<void> signOut();
}

class AccountStatus {
  const AccountStatus(this.email, this.pro);
  final String email;
  final bool pro;
}

/// [keyFull]: signed in fine, but this device's friend key is on two other
/// accounts.
enum RefreshNote { keyFull, offline }

class Refreshed {
  const Refreshed(this.account, [this.note]);
  final AccountStatus? account;
  final RefreshNote? note;
}

/// POSTs JSON with headers, returns (status, body). Injectable for tests.
typedef AuthPost = Future<(int, String)> Function(Uri url, Map<String, String> headers, String body);

Future<(int, String)> _httpPost(Uri url, Map<String, String> headers, String body) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.postUrl(url);
    req.headers.contentType = ContentType.json;
    headers.forEach(req.headers.set);
    req.write(body);
    final res = await req.close().timeout(const Duration(seconds: 20));
    return (res.statusCode, await res.transform(utf8.decoder).join());
  } finally {
    client.close();
  }
}

const unreachableMessage = 'Couldn’t reach AmaaZine. Check your connection and try again.';
const tooManyMessage = 'Too many tries. Please wait a while and try again.';
const deleteConfirmText = 'delete my account';

/// How often the pass is renewed while online (O6).
const refreshAfterSeconds = 24 * 3600;

class AccountService {
  AccountService(
    this._repo,
    this._pro, {
    required Future<AuthGateway> Function() gateway,
    Map<String, String>? keys,
    AuthPost? post,
    int Function()? nowMs,
    this.emailSignIn = emailSignInEnabled,
  })  : _gatewayOf = gateway,
        _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch),
        _post = post ?? _httpPost,
        _checker = ProService(_repo, keys: keys ?? accountPassKeys, nowMs: nowMs);

  final ZineRepository _repo;
  final ProService _pro;
  final ProService _checker;
  final Future<AuthGateway> Function() _gatewayOf;
  final AuthPost _post;
  final int Function() _nowMs;

  static const _meta = 'account';

  /// Whether the screens offer an emailed code as well as Google.
  final bool emailSignIn;

  int get _nowSeconds => _nowMs() ~/ 1000;

  Future<Map<Object?, Object?>?> _stored() async {
    final v = await _repo.getMeta(_meta);
    return v is Map && v['userId'] is String && v['email'] is String ? v : null;
  }

  Future<void> _store(Session s, String? pass, int checkedAt) =>
      _repo.setMeta(_meta, {'userId': s.userId, 'email': s.email, 'pass': pass, 'checkedAt': checkedAt});

  Future<void> _forget() => _repo.setMeta(_meta, null);

  /// Who is signed in and whether that gives Pro, from this device only (works
  /// offline).
  Future<AccountStatus?> load() async {
    final a = await _stored();
    if (a == null) return null;
    final pass = a['pass'];
    final s = await _checker.checkPass(pass is String ? pass : null, a['userId'] as String);
    return AccountStatus(a['email'] as String, s.pro);
  }

  Future<bool> refreshDue() async {
    final a = await _stored();
    if (a == null) return false;
    final at = a['checkedAt'];
    return _nowSeconds - (at is num ? at.toInt() : 0) >= refreshAfterSeconds;
  }

  Future<(int, String)> _call(String name, Session s, Object body) => _post(
        Uri.parse('$supabaseUrl/functions/v1/$name'),
        {'apikey': supabasePublishableKey, 'authorization': 'Bearer ${s.accessToken}'},
        jsonEncode(body),
      );

  Future<Refreshed> _offline() async => Refreshed(await load(), RefreshNote.offline);

  /// Asks the server for a fresh pass and links this device's friend key to the
  /// account. Offline keeps what is stored (the pass is trusted until it
  /// expires).
  Future<Refreshed> refresh() async {
    final Session? session;
    try {
      session = await (await _gatewayOf()).session();
    } catch (_) {
      return _offline();
    }
    if (session == null) {
      await _forget(); // revoked or expired for good
      await resetPostHogUser();
      return const Refreshed(null);
    }
    RefreshNote? note;
    (int, String) res;
    try {
      final key = await _pro.devicePass();
      res = await _call('entitlement', session, key == null ? const <String, Object>{} : {'devicePass': key});
      if (res.$1 == 409) note = RefreshNote.keyFull;
      // A friend pass the server won't take must not block the account's own Pro.
      if (res.$1 == 409 || (res.$1 == 400 && key != null)) {
        res = await _call('entitlement', session, const <String, Object>{});
      }
    } catch (_) {
      return _offline();
    }
    Object? pass;
    try {
      final d = jsonDecode(res.$2);
      if (d is Map) pass = d['pass'];
    } on FormatException {
      // handled below
    }
    if (res.$1 != 200 || pass is! String) return _offline();
    final checked = await _checker.checkPass(pass, session.userId);
    // Signed out while we were waiting: don't bring the account back.
    if (await _stored() == null) return const Refreshed(null);
    await _store(session, checked.pro ? pass : null, _nowSeconds);
    return Refreshed(await load(), note);
  }

  Future<Refreshed> _signedIn(Session session) async {
    final old = await _stored();
    final pass = old?['userId'] == session.userId ? old!['pass'] : null;
    await _store(session, pass is String ? pass : null, 0);
    await identifyPostHogUser(session.userId, email: session.email);
    final r = await refresh();
    return Refreshed(r.account ?? AccountStatus(session.email, false), r.note);
  }

  /// Throws [AuthFailure] when the email can't be sent.
  Future<void> sendCode(String email) async => (await _gatewayOf()).sendCode(email.trim());

  /// Throws [AuthFailure] for a wrong or expired code.
  Future<Refreshed> verifyCode(String email, String code) async =>
      _signedIn(await (await _gatewayOf()).verifyCode(email.trim(), code.replaceAll(RegExp(r'\s'), '')));

  /// Null when the person backed out. Throws [AuthFailure] on a real problem.
  Future<Refreshed?> signInWithGoogle() async {
    final s = await (await _gatewayOf()).signInWithGoogle();
    return s == null ? null : _signedIn(s);
  }

  /// Zines and any friend-key Pro stay; only the account leaves this device.
  Future<void> signOut() async {
    await _forget();
    await resetPostHogUser();
    try {
      await (await _gatewayOf()).signOut();
    } catch (_) {
      // offline: the stored account is already gone
    }
  }

  /// Throws [AuthFailure] if the account wasn't deleted.
  Future<void> deleteAccount() async {
    final (int, String) res;
    try {
      final session = await (await _gatewayOf()).session();
      if (session == null) throw const AuthFailure('Please sign in again, then delete the account.');
      res = await _call('delete-account', session, {'confirm': deleteConfirmText});
    } on AuthFailure {
      rethrow;
    } catch (_) {
      throw const AuthFailure(unreachableMessage);
    }
    if (res.$1 == 429) throw const AuthFailure(tooManyMessage);
    if (res.$1 != 200) throw const AuthFailure('The account wasn’t deleted. Please try again.');
    await signOut();
  }
}
