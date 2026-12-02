// Is this device Pro? Reads the stored Pro pass, checks its Ed25519 signature
// and applies the rules in domain/core/pro.dart. Also redeems friend keys and
// keeps the free export count. Port of web/src/app/pro.ts.

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

import '../../domain/core/config.dart';
import '../../domain/core/pro.dart';
import '../../domain/core/pro_key.dart';
import '../../domain/core/quota.dart';
import '../repositories/zine_repository.dart';

class ProStatus {
  const ProStatus(this.pro, this.claims, this.problem);
  static const free = ProStatus(false, null, null);
  final bool pro;
  final ProPassClaims? claims;
  final PassProblem? problem;
}

sealed class RedeemOutcome {
  const RedeemOutcome();
}

class Redeemed extends RedeemOutcome {
  const Redeemed(this.devicesUsed, this.maxDevices);
  final int devicesUsed;
  final int maxDevices;
}

class RedeemFailed extends RedeemOutcome {
  const RedeemFailed(this.message);
  final String message;
}

/// POSTs JSON, returns (status, body). Injectable for tests.
typedef JsonPost = Future<(int, String)> Function(Uri url, String body);

Future<(int, String)> _httpPost(Uri url, String body) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.postUrl(url);
    req.headers.contentType = ContentType.json;
    req.write(body);
    final res = await req.close().timeout(const Duration(seconds: 20));
    return (res.statusCode, await res.transform(utf8.decoder).join());
  } finally {
    client.close();
  }
}

const _messages = {
  'invalid-key': 'That key isn’t right. Check it and try again.',
  'key-full': 'That key is already in use on its two devices.',
  'key-revoked': 'That key has been switched off.',
  'rate-limited': 'Too many tries. Please wait an hour and try again.',
  'bad-request': 'That doesn’t look like a key.',
};

class ProService {
  ProService(this._repo, {Map<String, String>? keys, String? apiBase, JsonPost? post, int Function()? nowMs})
      : _keys = keys ?? proPassKeys,
        _apiBase = apiBase ?? proApiBase,
        _post = post ?? _httpPost,
        _nowMs = nowMs ?? (() => DateTime.now().millisecondsSinceEpoch);

  final ZineRepository _repo;
  final Map<String, String> _keys;
  final String _apiBase;
  final JsonPost _post;
  final int Function() _nowMs;

  static const _passMeta = 'proPass';
  static const _deviceMeta = 'deviceId';
  static const _exportMeta = 'exportLog';
  static const _keyMeta = 'proKey';

  /// A random id for this install, made once (same shape as the web's).
  Future<String> deviceId() async {
    final have = await _repo.getMeta(_deviceMeta);
    if (have is String && have.isNotEmpty) return have;
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    final id = 'd_${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}';
    await _repo.setMeta(_deviceMeta, id);
    return id;
  }

  Future<ProStatus> checkPass(String? token, String deviceId) async {
    if (token == null || token.isEmpty) return ProStatus.free;
    final pass = parsePass(token);
    if (pass == null) return const ProStatus(false, null, PassProblem.malformed);
    bool? ok;
    final raw = _keys[pass.claims.kid];
    final keyBytes = raw == null ? null : base64UrlDecodeNoPad(raw);
    if (keyBytes != null && keyBytes.length == 32) {
      try {
        ok = await Ed25519().verify(
          utf8.encode(pass.signedText),
          signature: Signature(pass.signature, publicKey: SimplePublicKey(keyBytes, type: KeyPairType.ed25519)),
        );
      } catch (_) {
        ok = false;
      }
    }
    final problem = judgePass(pass, ok, deviceId, _nowMs() ~/ 1000);
    return ProStatus(problem == null, pass.claims, problem);
  }

  Future<ProStatus> load() async {
    final token = await _repo.getMeta(_passMeta);
    return checkPass(token is String ? token : null, await deviceId());
  }

  /// This device's friend-key pass, to link to an account; null without one.
  Future<String?> devicePass() async {
    final token = await _repo.getMeta(_passMeta);
    if (token is! String) return null;
    final s = await checkPass(token, await deviceId());
    return s.pro && s.claims?.src == 'key' ? token : null;
  }

  Future<ProStatus> savePass(String token) async {
    final s = await checkPass(token, await deviceId());
    if (s.pro) await _repo.setMeta(_passMeta, token.trim());
    return s;
  }

  Future<RedeemOutcome> redeem(String key) async {
    final (int, String) res;
    try {
      res = await _post(Uri.parse('$_apiBase/api/v1/redeem'), jsonEncode({'key': key, 'deviceId': await deviceId()}));
    } catch (_) {
      return const RedeemFailed('Couldn’t reach ZineMaker. Check your connection and try again.');
    }
    Map<Object?, Object?> data = const {};
    try {
      final d = jsonDecode(res.$2);
      if (d is Map) data = d;
    } on FormatException {
      // handled below
    }
    final pass = data['pass'];
    if (res.$1 != 200 || pass is! String) {
      return RedeemFailed(_messages[data['error']] ?? 'Something went wrong. Please try again.');
    }
    final s = await savePass(pass);
    if (!s.pro) return const RedeemFailed('The key worked but this app couldn’t verify it. Please update the app.');
    await _repo.setMeta(_keyMeta, formatProKey(key));
    return Redeemed((data['devicesUsed'] as num?)?.toInt() ?? 1, (data['maxDevices'] as num?)?.toInt() ?? 2);
  }

  /// The friend key redeemed on this device, to show (and copy) in the menu.
  Future<String?> savedKey() async {
    final v = await _repo.getMeta(_keyMeta);
    return v is String ? v : null;
  }

  Future<int> exportsLeftThisMonth(int limit) async =>
      exportsLeft(ExportLog.fromJson(await _repo.getMeta(_exportMeta)), limit, _nowMs());

  Future<void> countExport() async =>
      _repo.setMeta(_exportMeta, recordExport(ExportLog.fromJson(await _repo.getMeta(_exportMeta)), _nowMs()).toJson());
}
