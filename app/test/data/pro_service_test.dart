// Pro pass checks, friend-key redemption and the free export allowance.
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/data/repositories/image_files.dart';
import 'package:zinemaker/data/repositories/zine_repository.dart';
import 'package:zinemaker/data/services/pro_service.dart';
import 'package:zinemaker/domain/core/pro.dart';
import 'package:zinemaker/domain/core/quota.dart';

import 'support/host_sqlite.dart';

// Signed by the web's WebCrypto (Node), so this checks the two apps agree on the format.
const webFixture = (
  publicKey: 'Jiyb7oGC2jfUxl7I6S1tPLpeU_CbMypQ9ePVh_85p5s',
  kid: 'kt',
  deviceId: 'd_0f0e0d0c-0b0a-4908-8706-050403020100',
  pass:
      'zmp1.eyJzdWIiOiJkXzBmMGUwZDBjLTBiMGEtNDkwOC04NzA2LTA1MDQwMzAyMDEwMCIsInBybyI6dHJ1ZSwia2lkIjoia3QiLCJzcmMiOiJrZXkiLCJpYXQiOjE3OTYwMDAwMDAsImV4cCI6bnVsbCwia2V5SWQiOiIxYjU4MzFlYjk3In0.NKm57ZTIh7cIR_9KitJaS0w4ankDLWMVbuuB822MA_zqMnwg6rtsPizAdX3MU8MUDbTieUF4fXxCQIAuuHWfCQ',
);

Future<(String pub, Future<String> Function(Map<String, Object?>) sign)> signer() async {
  final algo = Ed25519();
  final kp = await algo.newKeyPair();
  final pub = base64UrlEncodeNoPad((await kp.extractPublicKey()).bytes);
  Future<String> sign(Map<String, Object?> claims) async {
    final head = 'zmp1.${base64UrlEncodeNoPad(utf8.encode(jsonEncode(claims)))}';
    final sig = await algo.sign(utf8.encode(head), keyPair: kp);
    return '$head.${base64UrlEncodeNoPad(sig.bytes)}';
  }

  return (pub, sign);
}

void main() {
  late ZineRepository repo;
  setUp(() async {
    final db = memoryDatabase();
    repo = ZineRepository(db, FileImageStore(db, await tempDir()));
  });

  group('pass format', () {
    test('base64url round-trips without padding', () {
      for (var n = 0; n < 40; n++) {
        final b = List<int>.generate(n, (i) => (i * 37 + n) & 0xff);
        expect(base64UrlDecodeNoPad(base64UrlEncodeNoPad(b)), b);
      }
      expect(base64UrlDecodeNoPad('ab+/'), isNull);
    });

    test('rejects junk', () {
      expect(parsePass(''), isNull);
      expect(parsePass('zmp2.a.b'), isNull);
      expect(parsePass('zmp1.bm90IGpzb24.${base64UrlEncodeNoPad(List.filled(64, 0))}'), isNull);
    });

    test('a pass signed by the web verifies here', () async {
      final s = ProService(repo, keys: {webFixture.kid: webFixture.publicKey});
      final r = await s.checkPass(webFixture.pass, webFixture.deviceId);
      expect(r.pro, isTrue);
      expect(r.claims!.keyId, '1b5831eb97');
      expect((await s.checkPass(webFixture.pass, 'd_other')).problem, PassProblem.otherDevice);
    });
  });

  group('checkPass', () {
    const base = {'sub': 'd_1', 'pro': true, 'kid': 'k1', 'src': 'key', 'iat': 1000, 'exp': null};

    test('genuine passes unlock; forged, foreign, unknown-key and expired ones do not', () async {
      final (pub, sign) = await signer();
      final (_, fake) = await signer();
      final s = ProService(repo, keys: {'k1': pub}, nowMs: () => 2000 * 1000);
      expect((await s.checkPass(await sign(base), 'd_1')).pro, isTrue);
      expect((await s.checkPass(await fake(base), 'd_1')).problem, PassProblem.badSignature);
      expect((await s.checkPass(await sign({...base, 'kid': 'k9'}), 'd_1')).problem, PassProblem.unknownKey);
      expect((await s.checkPass(await sign({...base, 'exp': 1500}), 'd_1')).problem, PassProblem.expired);
      expect((await s.checkPass(await sign({...base, 'pro': false}), 'd_1')).problem, PassProblem.notPro);
      expect((await s.checkPass(null, 'd_1')).pro, isFalse);
    });

    test('with no keys configured nothing unlocks', () async {
      final (_, sign) = await signer();
      expect((await ProService(repo).checkPass(await sign(base), 'd_1')).pro, isFalse);
    });
  });

  group('redeem', () {
    test('a good key stores the pass, and Pro survives a restart', () async {
      final (pub, sign) = await signer();
      late Map<String, Object?> sent;
      final s = ProService(repo, keys: {'k1': pub}, post: (url, body) async {
        expect(url.path, '/api/v1/redeem');
        sent = (jsonDecode(body) as Map).cast();
        final pass = await sign({'sub': sent['deviceId'], 'pro': true, 'kid': 'k1', 'src': 'key', 'iat': 1, 'exp': null});
        return (200, jsonEncode({'pass': pass, 'devicesUsed': 1, 'maxDevices': 2}));
      });
      expect((await s.load()).pro, isFalse);
      final r = await s.redeem('ZM-ABCD-EFGH-JKLM-NPQR');
      expect(r, isA<Redeemed>());
      expect(sent['deviceId'], matches(RegExp(r'^d_[0-9a-f-]{36}$')));
      expect((await ProService(repo, keys: {'k1': pub}).load()).pro, isTrue);
    });

    test('server refusals and network failures become friendly messages', () async {
      ProService with_(int code, String body) => ProService(repo, post: (_, _) async => (code, body));
      expect(((await with_(409, '{"error":"key-full"}').redeem('x')) as RedeemFailed).message, contains('two devices'));
      expect(((await with_(404, '{"error":"invalid-key"}').redeem('x')) as RedeemFailed).message, contains('isn’t right'));
      expect(((await with_(500, 'oops').redeem('x')) as RedeemFailed).message, contains('went wrong'));
      final offline = ProService(repo, post: (_, _) async => throw Exception('offline'));
      expect(((await offline.redeem('x')) as RedeemFailed).message, contains('connection'));
    });

    test('a pass for another device from the server is not kept', () async {
      final (pub, sign) = await signer();
      final s = ProService(repo, keys: {'k1': pub}, post: (_, _) async {
        final pass = await sign({'sub': 'd_someone-else', 'pro': true, 'kid': 'k1', 'src': 'key', 'iat': 1, 'exp': null});
        return (200, jsonEncode({'pass': pass}));
      });
      expect(await s.redeem('x'), isA<RedeemFailed>());
      expect((await s.load()).pro, isFalse);
    });
  });

  group('free export allowance', () {
    test('counts per month and resets', () async {
      var now = DateTime.utc(2026, 11, 30, 10).millisecondsSinceEpoch;
      final s = ProService(repo, nowMs: () => now);
      expect(await s.exportsLeftThisMonth(20), 20);
      for (var i = 0; i < 20; i++) {
        await s.countExport();
      }
      expect(await s.exportsLeftThisMonth(20), 0);
      now = DateTime.utc(2026, 12, 1).millisecondsSinceEpoch;
      expect(await s.exportsLeftThisMonth(20), 20);
    });

    test('reset date crosses the year end', () {
      expect(resetDate(DateTime.utc(2026, 12, 31, 23).millisecondsSinceEpoch), DateTime.utc(2027, 1, 1));
      expect(monthOf(DateTime.utc(2026, 1, 5).millisecondsSinceEpoch), '2026-01');
    });
  });
}
