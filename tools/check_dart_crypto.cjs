// Opens with WebCrypto, the way the web app's code does, what the Dart crypto wrote in
// test_screens/out/crypto_from_dart.json (test/crypto_test.dart, "writes what WebCrypto reads"): the vault
// with its password, the sealed messages key, and a message between two Dart key pairs.
// Run:  tools/test.sh test/crypto_test.dart && node tools/check_dart_crypto.cjs
'use strict';
const fs = require('fs');
const path = require('path');
const assert = require('assert');
const { subtle } = require('crypto').webcrypto;

const te = new TextEncoder(), td = new TextDecoder();
const unb64 = s => Uint8Array.from(Buffer.from(s, 'base64'));
const b64 = buf => Buffer.from(buf).toString('base64');
const EC = { name: 'ECDH', namedCurve: 'P-256' };
const d = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'test_screens', 'out', 'crypto_from_dart.json'), 'utf8'));

(async () => {
  // backend.js openVault
  const base = await subtle.importKey('raw', te.encode(d.pass), 'PBKDF2', false, ['deriveKey']);
  const pk = await subtle.deriveKey({ name: 'PBKDF2', salt: unb64(d.vault.salt), iterations: d.vault.it, hash: 'SHA-256' },
    base, { name: 'AES-GCM', length: 256 }, false, ['decrypt']);
  const raw = await subtle.decrypt({ name: 'AES-GCM', iv: unb64(d.vault.iv), additionalData: te.encode('vault:' + d.uid) },
    pk, unb64(d.vault.ct));
  assert.strictEqual(raw.byteLength, 32);
  // backend.js unseal
  const vault = await subtle.importKey('raw', raw, 'AES-GCM', false, ['decrypt']);
  const doc = d.sealed.doc;
  assert.strictEqual(doc.v, 1);
  const plain = await subtle.decrypt({ name: 'AES-GCM', iv: unb64(doc.iv), additionalData: te.encode(d.sealed.path) },
    vault, unb64(doc.ct));
  const value = JSON.parse(td.decode(plain));
  assert.deepStrictEqual(value, d.sealed.value);
  assert.strictEqual(td.decode(plain), JSON.stringify(d.sealed.value));
  // messages.js dmSetup and sharedKey, both ways
  const shared = async (me, peer) => {
    const priv = await subtle.importKey('jwk', { ...me.priv }, EC, false, ['deriveKey']);
    const pub = await subtle.importKey('jwk', { kty: 'EC', crv: 'P-256', x: peer.pub.x, y: peer.pub.y, ext: true }, EC, false, []);
    return subtle.deriveKey({ name: 'ECDH', public: pub }, priv, { name: 'AES-GCM', length: 256 }, true, ['encrypt', 'decrypt']);
  };
  await subtle.importKey('jwk', d.a.pub, EC, true, []); // the public JWK as exported imports as is
  const kab = await shared(d.a, d.b), kba = await shared(d.b, d.a);
  assert.strictEqual(b64(await subtle.exportKey('raw', kab)), d.shared);
  assert.strictEqual(b64(await subtle.exportKey('raw', kba)), d.shared);
  // messages.js decryptAll
  const m = d.msg;
  const pt = await subtle.decrypt({ name: 'AES-GCM', iv: unb64(m.iv), additionalData: te.encode(m.from + '>' + m.to) },
    kba, unb64(m.ct));
  assert.strictEqual(td.decode(pt), m.text);
  console.log('dart → webcrypto: ok');
})().catch(e => { console.error('dart → webcrypto: FAILED', e); process.exit(1); });
