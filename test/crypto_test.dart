// The accounts' lock (the vault) and the messages' keys against WebCrypto: test/fixtures/crypto_vectors.json is
// what the web app's code makes (tools/gen_crypto_vectors.cjs), and tools/check_dart_crypto.cjs opens with
// WebCrypto what the last test here writes.
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/community/crypto.dart';
import 'package:nafas/community/vault.dart';

/// Hands out the given bytes, in order, as the random ones.
class _GivenBytes implements Random {
  _GivenBytes(this.bytes);

  final List<int> bytes;
  var _at = 0;

  @override
  int nextInt(int max) {
    expect(max, 256);
    return bytes[_at++];
  }

  @override
  bool nextBool() => throw UnimplementedError();

  @override
  double nextDouble() => throw UnimplementedError();
}

Future<Uint8List> _derive(String pass, Uint8List salt, int rounds) async =>
    pbkdf2Sha256(utf8.encode(pass), salt, rounds);

Uint8List _url(String s) => base64Url.decode(base64Url.normalize(s));
String _unurl(List<int> b) => base64Url.encode(b).replaceAll('=', '');

void main() {
  final v = jsonDecode(File('test/fixtures/crypto_vectors.json').readAsStringSync()) as Map<String, Object?>;
  final pass = v['pass']! as String, uid = v['uid']! as String;
  final ecdh = v['ecdh']! as Map<String, Object?>;
  Map<String, Object?> jwk(String who, String part) =>
      ((ecdh[who]! as Map)[part] as Map).cast<String, Object?>();
  final msg = (ecdh['msg']! as Map).cast<String, Object?>();
  final shared = unb64(ecdh['shared']! as String);
  final aad = utf8.encode('${msg['from']}>${msg['to']}');

  test('PBKDF2 matches WebCrypto', () {
    final all = (v['pbkdf2']! as List).cast<Map<String, Object?>>();
    expect(all.map((p) => p['it']), [1, 1000, 600000, 1]);
    for (final p in all) {
      final key = pbkdf2Sha256(utf8.encode(p['pass']! as String), unb64(p['salt']! as String), p['it']! as int,
          p['len']! as int);
      expect(b64(key), p['key'], reason: '${p['pass']} ${p['it']}');
    }
  });

  test('opens the web app\'s vault', () async {
    final vaults = (v['vaults']! as List).cast<Map<String, Object?>>();
    for (final x in vaults) {
      final doc = x['doc']! as Map<String, Object?>;
      expect(b64((await openVault(uid, pass, doc, derive: deriveInIsolate))!), x['raw']);
    }
    final doc = vaults.first['doc']! as Map<String, Object?>;
    expect(await openVault(uid, 'wrong password', doc, derive: _derive), isNull);
    expect(await openVault('u_OTHER', pass, doc, derive: _derive), isNull);
    expect(await openVault(uid, pass, {...doc, 'it': 1000.5}, derive: _derive), isNull);
    expect(await openVault(uid, pass, {...doc, 'it': 0}, derive: _derive), isNull);
    expect(await openVault(uid, pass, {...doc, 'ct': 5}, derive: _derive), isNull);
    expect(await openVault(uid, pass, null, derive: _derive), isNull);
    expect(await openVault(uid, pass, 'x', derive: _derive), isNull);
  });

  test('makes the vault the web app makes', () async {
    final x = (v['vaults']! as List).first as Map<String, Object?>;
    final given = _GivenBytes(unb64(x['rnd']! as String));
    final made = await makeVault(uid, pass, derive: _derive, rounds: 1000, random: given);
    expect(made.doc, x['doc']);
    expect(b64(made.key), x['raw']);
    expect(made.doc['it'], isA<int>());
  });

  test('opens and seals private docs like the web app', () {
    final s = (v['sealed']! as Map).cast<String, Object?>();
    final key = unb64(s['key']! as String), path = s['path']! as String;
    final doc = (s['doc']! as Map).cast<String, Object?>();
    expect(unsealDoc(key, path, doc), s['value']);
    expect(sealDoc(key, path, s['value'], _GivenBytes(unb64(doc['iv']! as String))), doc);
    expect(unsealDoc(key, 'data/users/$uid/other', doc), isNull);
    expect(unsealDoc(key, path, {...doc, 'v': 2}), isNull);
    expect(unsealDoc(key, path, {...doc, 'iv': 7}), isNull);
    expect(unsealDoc(null, path, doc), isNull);
    expect(unsealDoc(randomBytes(32), path, doc), isNull);
    expect(unsealDoc(key, path, sealDoc(key, path, {'a': '💙', 'n': 2})), {'a': '💙', 'n': 2});
  });

  test('reads a message the web app sent', () {
    expect(p256Shared(jwk('a', 'priv'), jwk('b', 'pub')), shared);
    expect(p256Shared(jwk('b', 'priv'), jwk('a', 'pub')), shared);
    final iv = unb64(msg['iv']! as String);
    expect(utf8.decode(aesGcmOpen(shared, iv, unb64(msg['ct']! as String), aad)!), msg['text']);
    expect(b64(aesGcmSeal(shared, iv, utf8.encode(msg['text']! as String), aad)), msg['ct']);
  });

  test('a public key off the curve is refused', () {
    final off = (v['offCurve']! as Map).cast<String, Object?>();
    expect(off['refused'], isTrue);
    final priv = jwk('a', 'priv'), pub = jwk('b', 'pub');
    expect(p256Shared(priv, (off['pub']! as Map).cast<String, Object?>()), isNull);
    expect(p256Shared(priv, {...pub, 'x': _unurl(_url(pub['x']! as String).sublist(1))}), isNull);
    expect(p256Shared(priv, {...pub, 'y': 'not base64!'}), isNull);
    expect(p256Shared(priv, {...pub, 'x': (pub['x']! as String).replaceAll('-', '+').replaceAll('_', '/')}),
        (pub['x']! as String).contains(RegExp('[-_]')) ? isNull : shared);
    expect(p256Shared({...priv, 'd': _unurl(Uint8List(32))}, pub), isNull);
    final n = BigInt.parse('ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551', radix: 16);
    expect(p256Shared({...priv, 'd': _unurl(_beBytes(n))}, pub), isNull);
    expect(p256Shared(priv, {...pub, 'y': 5}), isNull);
    // A point of the curve with a small x: written with x + p, it is the same point mod p, but WebCrypto
    // takes no coordinate of p or more.
    final p = BigInt.parse('ffffffff00000001000000000000000000000000ffffffffffffffffffffffff', radix: 16);
    final bb = BigInt.parse('5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b', radix: 16);
    var x = BigInt.zero, y = BigInt.zero;
    for (var i = 1;; i++) {
      x = BigInt.from(i);
      final rhs = (x * x * x - BigInt.from(3) * x + bb) % p;
      y = rhs.modPow((p + BigInt.one) >> 2, p);
      if (y * y % p == rhs) break;
    }
    final small = {...pub, 'x': _unurl(_beBytes(x)), 'y': _unurl(_beBytes(y))};
    expect(p256Shared(priv, small), hasLength(32));
    expect(p256Shared(priv, {...small, 'x': _unurl(_beBytes(x + p))}), isNull);
  });

  test('a flipped byte does not open', () {
    final iv = unb64(msg['iv']! as String);
    expect(aesGcmOpen(shared, iv, unb64(ecdh['flipped']! as String), aad), isNull);
    expect(aesGcmOpen(shared, iv, unb64(msg['ct']! as String), utf8.encode('uB>uA')), isNull);
    expect(aesGcmOpen(shared, iv, Uint8List(10), aad), isNull);
  });

  test('writes what WebCrypto reads', () async {
    final a = p256Generate(), b = p256Generate();
    expect(a.priv.keys.toList(), ['key_ops', 'ext', 'kty', 'x', 'y', 'crv', 'd']);
    expect(a.pub.keys.toList(), ['key_ops', 'ext', 'kty', 'x', 'y', 'crv']);
    expect(a.priv['key_ops'], ['deriveKey']);
    final k1 = p256Shared(a.priv, b.pub)!, k2 = p256Shared(b.priv, a.pub)!;
    expect(k1, k2);
    final iv = randomBytes(12), text = 'Ça va? 🌿 لاباس';
    final ct = aesGcmSeal(k1, iv, utf8.encode(text), utf8.encode('dA>dB'));
    const duid = 'u_DART', dpass = 'mot de passe ✓';
    final made = await makeVault(duid, dpass, derive: deriveInIsolate);
    expect(made.doc['it'], vaultRounds);
    expect(await openVault(duid, dpass, made.doc, derive: _derive), made.key);
    const path = 'data/users/$duid/dmkey';
    final value = {'priv': a.priv, 'pub': a.pub};
    final sealed = sealDoc(made.key, path, value);
    final out = File('test_screens/out/crypto_from_dart.json')..parent.createSync(recursive: true);
    out.writeAsStringSync(jsonEncode({
      'uid': duid,
      'pass': dpass,
      'vault': made.doc,
      'sealed': {'path': path, 'doc': sealed, 'value': value},
      'a': {'priv': a.priv, 'pub': a.pub},
      'b': {'priv': b.priv, 'pub': b.pub},
      'shared': b64(k1),
      'msg': {'from': 'dA', 'to': 'dB', 'iv': b64(iv), 'ct': b64(ct), 'text': text},
    }));
  });
}

Uint8List _beBytes(BigInt n) =>
    Uint8List.fromList(List.generate(32, (i) => (n >> (8 * (31 - i))).toUnsigned(8).toInt()));
