// Account sign-in logic against a fake Supabase and server, with real Ed25519
// passes (mirrors web/test/app/account.test.ts).

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/db/app_database.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/data/services/account_service.dart';
import 'package:zinemaker/data/services/pro_service.dart';
import 'package:zinemaker/domain/core/pro.dart';

const _session = Session(userId: 'u1', email: 'a@example.test', accessToken: 't');
const _now = 1000000;

class _Gateway implements AuthGateway {
  Session? current = _session;
  bool offline = false;

  @override
  Future<void> sendCode(String email) async {}
  @override
  Future<Session> verifyCode(String email, String code) async {
    if (code != '123456') throw const AuthFailure('wrong');
    return _session;
  }

  @override
  Future<Session?> signInWithGoogle() async => null;
  @override
  Future<Session?> session() async {
    if (offline) throw const SocketException('offline');
    return current;
  }

  @override
  Future<void> signOut() async {}
}

void main() {
  late Directory dir;
  late AppDatabase db;
  late ZineRepository repo;
  late _Gateway gateway;
  late AccountService service;
  var now = _now;
  var status = 200;
  final calls = <String>[];

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('zm_account');
    db = AppDatabase(NativeDatabase.memory());
    repo = ZineRepository(db, FileImageStore(db, dir));
    gateway = _Gateway();
    now = _now;
    status = 200;
    calls.clear();
    final pair = await Ed25519().newKeyPair();
    final pub = base64UrlEncodeNoPad((await pair.extractPublicKey()).bytes);
    final claims = {'sub': 'u1', 'pro': true, 'kid': 'a1', 'src': 'grant', 'iat': _now, 'exp': _now + 14 * 86400};
    final head = 'zmp1.${base64UrlEncodeNoPad(utf8.encode(jsonEncode(claims)))}';
    final sig = await Ed25519().sign(utf8.encode(head), keyPair: pair);
    final pass = '$head.${base64UrlEncodeNoPad(sig.bytes)}';
    service = AccountService(
      repo,
      ProService(repo),
      gateway: () async => gateway,
      keys: {'a1': pub},
      nowMs: () => now * 1000,
      post: (url, headers, body) async {
        calls.add(url.path);
        return (status, jsonEncode({'pass': pass}));
      },
    );
  });

  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  test('a wrong code leaves the device signed out', () async {
    await expectLater(service.verifyCode(_session.email, '000000'), throwsA(isA<AuthFailure>()));
    expect(await service.load(), isNull);
    expect(await service.signInWithGoogle(), isNull); // picker closed
    expect(await service.load(), isNull);
  });

  test('a Pro account unlocks, stays unlocked offline and lapses with the pass', () async {
    final r = await service.verifyCode(_session.email, ' 123 456 ');
    expect(r.account!.pro, isTrue);
    expect(r.note, isNull);
    gateway.offline = true;
    final off = await service.refresh();
    expect(off.note, RefreshNote.offline);
    expect(off.account!.pro, isTrue);
    now = _now + 15 * 86400;
    expect((await service.load())!.pro, isFalse);
  });

  test('is due for renewal after a day', () async {
    expect(await service.refreshDue(), isFalse);
    await service.verifyCode(_session.email, '123456');
    expect(await service.refreshDue(), isFalse);
    now = _now + refreshAfterSeconds;
    expect(await service.refreshDue(), isTrue);
  });

  test('a revoked session signs the device out', () async {
    await service.verifyCode(_session.email, '123456');
    gateway.current = null;
    await service.refresh();
    expect(await service.load(), isNull);
  });

  test('sign out and delete forget the account; a failed delete keeps it', () async {
    await service.verifyCode(_session.email, '123456');
    await service.signOut();
    expect(await service.load(), isNull);

    await service.verifyCode(_session.email, '123456');
    status = 500;
    await expectLater(service.deleteAccount(), throwsA(isA<AuthFailure>()));
    expect(await service.load(), isNotNull);
    status = 200;
    await service.deleteAccount();
    expect(await service.load(), isNull);
    expect(calls.last, '/functions/v1/delete-account');
  });
}
