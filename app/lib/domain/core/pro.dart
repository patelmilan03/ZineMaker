// The Pro pass: a small signed token that says "this device has Pro".
// Dart port of web/src/core/pro.ts. Pure: parsing and the rules for accepting
// a pass. The Ed25519 signature check is done by the caller (ProService).
//
// Format:  zmp1.<payload>.<signature>
//   payload   = base64url(JSON claims), no padding
//   signature = base64url(Ed25519 signature over the ASCII text "zmp1.<payload>")

import 'dart:convert';
import 'dart:typed_data';

const proPassPrefix = 'zmp1';

class ProPassClaims {
  const ProPassClaims({required this.sub, required this.pro, required this.kid, required this.src, required this.iat, this.exp, this.keyId});

  /// Who the pass is for: this device's id now; an account id later.
  final String sub;
  final bool pro;

  /// Which signing key made it.
  final String kid;

  /// Where Pro came from: 'key' (friend key), later 'purchase' or 'grant'.
  final String src;
  final int iat;

  /// Null means it never expires.
  final int? exp;

  /// The redeemed key's public id, so key-Pro can be claimed by an account later.
  final String? keyId;

  static ProPassClaims? fromJson(Object? v) {
    if (v is! Map) return null;
    final sub = v['sub'], pro = v['pro'], kid = v['kid'], src = v['src'], iat = v['iat'], exp = v['exp'], keyId = v['keyId'];
    if (sub is! String || pro is! bool || kid is! String || src is! String || iat is! num) return null;
    if (exp != null && exp is! num) return null;
    if (keyId != null && keyId is! String) return null;
    return ProPassClaims(sub: sub, pro: pro, kid: kid, src: src, iat: iat.toInt(), exp: (exp as num?)?.toInt(), keyId: keyId as String?);
  }
}

class ParsedPass {
  const ParsedPass(this.claims, this.signedText, this.signature);
  final ProPassClaims claims;

  /// The bytes the signature covers: `zmp1.<payload>`.
  final String signedText;
  final Uint8List signature;
}

enum PassProblem { malformed, unknownKey, badSignature, otherDevice, expired, notPro }

final _b64url = RegExp(r'^[A-Za-z0-9_-]*$');

Uint8List? base64UrlDecodeNoPad(String s) {
  if (!_b64url.hasMatch(s) || s.length % 4 == 1) return null;
  try {
    return base64Url.decode(s + '=' * ((4 - s.length % 4) % 4));
  } on FormatException {
    return null;
  }
}

String base64UrlEncodeNoPad(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// Splits and decodes a pass. Says nothing about whether it is genuine.
ParsedPass? parsePass(String token) {
  if (token.length > 4096) return null;
  final parts = token.trim().split('.');
  if (parts.length != 3 || parts[0] != proPassPrefix) return null;
  final payload = base64UrlDecodeNoPad(parts[1]);
  final signature = base64UrlDecodeNoPad(parts[2]);
  if (payload == null || signature == null || signature.length != 64) return null;
  Object? json;
  try {
    json = jsonDecode(utf8.decode(payload));
  } on FormatException {
    return null;
  }
  final claims = ProPassClaims.fromJson(json);
  if (claims == null) return null;
  return ParsedPass(claims, '${parts[0]}.${parts[1]}', signature);
}

/// The rules for a pass whose signature was checked. [signatureOk] is null
/// when the app doesn't know the signing key id.
PassProblem? judgePass(ParsedPass pass, bool? signatureOk, String deviceId, int nowSeconds) {
  if (signatureOk == null) return PassProblem.unknownKey;
  if (!signatureOk) return PassProblem.badSignature;
  final c = pass.claims;
  if (c.sub != deviceId) return PassProblem.otherDevice;
  if (c.exp != null && c.exp! <= nowSeconds) return PassProblem.expired;
  if (!c.pro) return PassProblem.notPro;
  return null;
}
