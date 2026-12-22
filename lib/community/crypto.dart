/// The community's crypto, byte for byte the web app's WebCrypto calls: PBKDF2-HMAC-SHA256 (the account's
/// lock), AES-GCM with a 16-byte tag after the ciphertext (private docs, messages), and P-256 ECDH with keys
/// as WebCrypto's JWK (messages). test/crypto_test.dart checks it against WebCrypto's own output.
library;

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Bytes as btoa writes them (standard alphabet, padded).
String b64(List<int> bytes) => base64Encode(bytes);

final _atobText = RegExp(r'^[A-Za-z0-9+/]*={0,2}$');
final _atobSpace = RegExp(r'[\t\n\f\r ]');

/// atob: the standard alphabet only, padding optional, spaces skipped; anything else throws.
Uint8List unb64(String s) {
  final t = s.replaceAll(_atobSpace, '');
  if (!_atobText.hasMatch(t)) throw FormatException('not base64', s);
  return base64Decode(base64.normalize(t));
}

final _secureRandom = Random.secure();

Uint8List randomBytes(int n, [Random? r]) {
  final g = r ?? _secureRandom;
  return Uint8List.fromList(List.generate(n, (_) => g.nextInt(256)));
}

// ---------- SHA-256 and PBKDF2 ----------

final _shaK = Uint32List.fromList(const [
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5, //
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
]);

final _shaInit = Uint32List.fromList(const [
  0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19, //
]);

int _rotr(int x, int n) => ((x >>> n) | (x << (32 - n))) & 0xFFFFFFFF;

/// One compression of the block in w[0..15] into the state s (w[16..63] is the schedule).
void _shaCompress(Uint32List s, Uint32List w) {
  for (var i = 16; i < 64; i++) {
    final x = w[i - 15], y = w[i - 2];
    w[i] = w[i - 16] + (_rotr(x, 7) ^ _rotr(x, 18) ^ (x >>> 3)) + w[i - 7] + (_rotr(y, 17) ^ _rotr(y, 19) ^ (y >>> 10));
  }
  var a = s[0], b = s[1], c = s[2], d = s[3], e = s[4], f = s[5], g = s[6], h = s[7];
  for (var i = 0; i < 64; i++) {
    final t1 = (h + (_rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25)) + ((e & f) ^ (~e & g)) + _shaK[i] + w[i]) & 0xFFFFFFFF;
    final t2 = (_rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c));
    h = g;
    g = f;
    f = e;
    e = (d + t1) & 0xFFFFFFFF;
    d = c;
    c = b;
    b = a;
    a = (t1 + t2) & 0xFFFFFFFF;
  }
  s[0] += a;
  s[1] += b;
  s[2] += c;
  s[3] += d;
  s[4] += e;
  s[5] += f;
  s[6] += g;
  s[7] += h;
}

/// SHA-256 going on from [start], the state after [before] bytes (whole blocks), over [data].
Uint32List _shaFrom(Uint32List start, int before, List<int> data) {
  final s = Uint32List.fromList(start), w = Uint32List(64);
  final m = Uint8List((data.length + 9 + 63) ~/ 64 * 64)
    ..setRange(0, data.length, data)
    ..[data.length] = 0x80;
  final view = ByteData.sublistView(m), bits = (before + data.length) * 8;
  view
    ..setUint32(m.length - 8, bits ~/ 0x100000000)
    ..setUint32(m.length - 4, bits & 0xFFFFFFFF);
  for (var at = 0; at < m.length; at += 64) {
    for (var i = 0; i < 16; i++) {
      w[i] = view.getUint32(at + i * 4);
    }
    _shaCompress(s, w);
  }
  return s;
}

/// Hashes the 8 words of [words] (32 bytes) going on from [start], the state after one block: the
/// result goes in [s].
void _shaOf32(Uint32List start, Uint32List words, Uint32List s, Uint32List w) {
  for (var i = 0; i < 8; i++) {
    w[i] = words[i];
  }
  w[8] = 0x80000000;
  for (var i = 9; i < 15; i++) {
    w[i] = 0;
  }
  w[15] = (64 + 32) * 8;
  s.setAll(0, start);
  _shaCompress(s, w);
}

/// PBKDF2-HMAC-SHA256. The two HMAC pads are hashed once, so a round costs two compressions: 600000
/// rounds take about a second (run it in an isolate).
Uint8List pbkdf2Sha256(List<int> password, List<int> salt, int iterations, [int length = 32]) {
  if (iterations < 1 || length < 1) throw ArgumentError('rounds and length must be 1 or more');
  var key = password;
  if (key.length > 64) key = _wordBytes(_shaFrom(_shaInit, 0, key));
  final inPad = Uint8List(64), outPad = Uint8List(64);
  for (var i = 0; i < 64; i++) {
    final k = i < key.length ? key[i] : 0;
    inPad[i] = k ^ 0x36;
    outPad[i] = k ^ 0x5c;
  }
  // the states after the pads' block, the same for every round
  final inner = Uint32List.fromList(_shaInit), outer = Uint32List.fromList(_shaInit), w = Uint32List(64);
  for (final (pad, state) in [(inPad, inner), (outPad, outer)]) {
    final view = ByteData.sublistView(pad);
    for (var i = 0; i < 16; i++) {
      w[i] = view.getUint32(i * 4);
    }
    _shaCompress(state, w);
  }
  final out = Uint8List(length), u = Uint32List(8), t = Uint32List(8), s = Uint32List(8);
  for (var block = 1, at = 0; at < length; block++, at += 32) {
    final first = Uint8List(salt.length + 4)..setAll(0, salt);
    ByteData.sublistView(first).setUint32(salt.length, block);
    _shaOf32(outer, _shaFrom(inner, 64, first), s, w);
    u.setAll(0, s);
    t.setAll(0, s);
    for (var j = 1; j < iterations; j++) {
      _shaOf32(inner, u, s, w);
      _shaOf32(outer, s, u, w);
      for (var i = 0; i < 8; i++) {
        t[i] ^= u[i];
      }
    }
    final bytes = _wordBytes(t);
    out.setRange(at, min(at + 32, length), bytes);
  }
  return out;
}

Uint8List _wordBytes(Uint32List words) {
  final b = Uint8List(words.length * 4), view = ByteData.sublistView(b);
  for (var i = 0; i < words.length; i++) {
    view.setUint32(i * 4, words[i]);
  }
  return b;
}

// ---------- AES-GCM ----------

GCMBlockCipher _gcm(bool seal, Uint8List key, Uint8List iv, List<int> aad) =>
    GCMBlockCipher(AESEngine())..init(seal, AEADParameters(KeyParameter(key), 128, iv, Uint8List.fromList(aad)));

/// The ciphertext followed by the 16-byte tag, as WebCrypto's encrypt.
Uint8List aesGcmSeal(Uint8List key, Uint8List iv, List<int> plain, List<int> aad) =>
    Uint8List.fromList(_gcm(true, key, iv, aad).process(Uint8List.fromList(plain)));

/// The plain bytes, or null when it does not open (another key, iv or aad, a changed byte, too short).
Uint8List? aesGcmOpen(Uint8List key, Uint8List iv, Uint8List sealed, List<int> aad) {
  try {
    return Uint8List.fromList(_gcm(false, key, iv, aad).process(sealed));
  } catch (_) {
    return null;
  }
}

// ---------- P-256 ----------

final _p256 = ECCurve_secp256r1();
final _p256P = BigInt.parse('ffffffff00000001000000000000000000000000ffffffffffffffffffffffff', radix: 16);
final _p256B = BigInt.parse('5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b', radix: 16);
final _jwkText = RegExp(r'^[A-Za-z0-9_-]+$');

/// A message key pair as WebCrypto's exportKey('jwk') gives it.
class P256Keys {
  const P256Keys(this.priv, this.pub);

  final Map<String, Object> priv, pub;
}

BigInt _bigOf(List<int> bytes) => bytes.fold(BigInt.zero, (a, b) => (a << 8) | BigInt.from(b));

Uint8List _bytes32(BigInt v) =>
    Uint8List.fromList(List.generate(32, (i) => (v >> (8 * (31 - i))).toUnsigned(8).toInt()));

String _jwk32(BigInt v) => base64Url.encode(_bytes32(v)).replaceAll('=', '');

/// A JWK coordinate: base64url without padding, exactly 32 bytes.
BigInt? _coord(Object? v) {
  if (v is! String || !_jwkText.hasMatch(v)) return null;
  try {
    final b = base64Url.decode(base64Url.normalize(v));
    return b.length == 32 ? _bigOf(b) : null;
  } on FormatException {
    return null;
  }
}

P256Keys p256Generate([Random? r]) {
  BigInt d;
  do {
    d = _bigOf(randomBytes(32, r));
  } while (d == BigInt.zero || d >= _p256.n);
  final q = (_p256.G * d)!;
  final x = _jwk32(q.x!.toBigInteger()!), y = _jwk32(q.y!.toBigInteger()!);
  return P256Keys(
    {'key_ops': const ['deriveKey'], 'ext': true, 'kty': 'EC', 'x': x, 'y': y, 'crv': 'P-256', 'd': _jwk32(d)},
    {'key_ops': const <String>[], 'ext': true, 'kty': 'EC', 'x': x, 'y': y, 'crv': 'P-256'},
  );
}

bool _isP256(Map<String, Object?> jwk) => jwk['kty'] == 'EC' && jwk['crv'] == 'P-256';

/// The 32-byte x of d·Q (WebCrypto's ECDH secret; the AES-GCM-256 key of the two people's messages), or
/// null for keys WebCrypto would not take: a private key not for deriveKey or with d outside [1, n-1], a
/// public key off the curve, coordinates of p or more, anything not 32 bytes of base64url.
Uint8List? p256Shared(Map<String, Object?> privJwk, Map<String, Object?> pubJwk) {
  final ops = privJwk['key_ops'];
  if (!_isP256(privJwk) || !_isP256(pubJwk) || (ops != null && (ops is! List || !ops.contains('deriveKey')))) {
    return null;
  }
  final d = _coord(privJwk['d']), x = _coord(pubJwk['x']), y = _coord(pubJwk['y']);
  if (d == null || x == null || y == null || d == BigInt.zero || d >= _p256.n || x >= _p256P || y >= _p256P) {
    return null;
  }
  if ((y * y - (x * x * x - BigInt.from(3) * x + _p256B)) % _p256P != BigInt.zero) return null;
  final s = _p256.curve.createPoint(x, y) * d;
  if (s == null || s.isInfinity) return null;
  return _bytes32(s.x!.toBigInteger()!);
}
