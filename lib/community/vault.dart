/// The account's vault, as the web app's backend.js makes it: 32 random bytes that lock the account's
/// private docs (`data/users/<id>/...`), kept in `vault/<id>` sealed under the password, and on the phone as
/// `nafas.vault.<id>`. Only the vault key stays on the phone; the password is never kept.
library;

import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'crypto.dart';

/// PBKDF2 rounds for a new vault: slow on purpose, done only when signing in.
const vaultRounds = 600000;

/// Turns the password into the key that seals the vault (PBKDF2-SHA256).
typedef Derive = Future<Uint8List> Function(String pass, Uint8List salt, int rounds);

/// The [Derive] the app uses: the rounds run in another isolate, so the screen keeps moving.
Future<Uint8List> deriveInIsolate(String pass, Uint8List salt, int rounds) =>
    Isolate.run(() => pbkdf2Sha256(utf8.encode(pass), salt, rounds));

List<int> _vaultAad(String uid) => utf8.encode('vault:$uid');

/// A new vault: its doc for `vault/<uid>` ({salt, it, iv, ct}) and its key.
Future<({Map<String, Object> doc, Uint8List key})> makeVault(String uid, String pass,
    {required Derive derive, int rounds = vaultRounds, Random? random}) async {
  final raw = randomBytes(32, random), salt = randomBytes(16, random), iv = randomBytes(12, random);
  final k = await derive(pass, salt, rounds);
  final ct = aesGcmSeal(k, iv, raw, _vaultAad(uid));
  return (doc: <String, Object>{'salt': b64(salt), 'it': rounds, 'iv': b64(iv), 'ct': b64(ct)}, key: raw);
}

/// The key in a vault doc, or null: no doc, a doc of another shape, or one that does not open with this
/// password (made under an older one, after a reset).
Future<Uint8List?> openVault(String uid, String pass, Object? doc, {required Derive derive}) async {
  if (doc is! Map) return null;
  final salt = doc['salt'], it = doc['it'], iv = doc['iv'], ct = doc['ct'];
  if (salt is! String || iv is! String || ct is! String || it is! int || it < 1) return null;
  try {
    final k = await derive(pass, unb64(salt), it);
    return aesGcmOpen(k, unb64(iv), unb64(ct), _vaultAad(uid));
  } on Object {
    return null;
  }
}

/// A private doc as stored: {v: 1, iv, ct}, the value's JSON sealed with its path as the AAD, so it cannot be
/// moved to another path.
Map<String, Object> sealDoc(Uint8List key, String path, Object? value, [Random? r]) {
  final iv = randomBytes(12, r);
  final ct = aesGcmSeal(key, iv, utf8.encode(jsonEncode(value)), utf8.encode(path));
  return {'v': 1, 'iv': b64(iv), 'ct': b64(ct)};
}

/// The value in a private doc, or null: locked (no key), another shape, or sealed with another vault.
Object? unsealDoc(Uint8List? key, String path, Object? doc) {
  if (key == null || doc is! Map || doc['v'] != 1) return null;
  final iv = doc['iv'], ct = doc['ct'];
  if (iv is! String || ct is! String) return null;
  try {
    final plain = aesGcmOpen(key, unb64(iv), unb64(ct), utf8.encode(path));
    if (plain == null) return null;
    final text = utf8.decode(plain, allowMalformed: true);
    return jsonDecode(text.startsWith('\ufeff') ? text.substring(1) : text);
  } on FormatException {
    return null;
  }
}
