// What the web app's WebCrypto makes, so the Dart crypto (lib/community/crypto.dart, vault.dart) can be
// checked byte for byte: test/crypto_test.dart. The vault and the private docs are made as js/app/backend.js
// makes them, the messages as js/community/messages.js does. Fixed bytes stand in for the random ones.
// Run:  node tools/gen_crypto_vectors.cjs
'use strict';
const fs = require('fs');
const path = require('path');
const { subtle } = require('crypto').webcrypto;

const te = new TextEncoder();
const b64 = buf => Buffer.from(buf).toString('base64');
const bytes = (n, seed) => Uint8Array.from({ length: n }, (_, i) => (seed * 31 + i * 17 + 7) & 0xff);
const hex = buf => Buffer.from(buf).toString('hex');

async function pbkdf2(pass, salt, it, bits = 256) {
  const base = await subtle.importKey('raw', te.encode(pass), 'PBKDF2', false, ['deriveBits']);
  return new Uint8Array(await subtle.deriveBits({ name: 'PBKDF2', salt, iterations: it, hash: 'SHA-256' }, base, bits));
}
// backend.js newVault with the given bytes
async function vault(uid, pass, raw, salt, iv, it) {
  const base = await subtle.importKey('raw', te.encode(pass), 'PBKDF2', false, ['deriveKey']);
  const k = await subtle.deriveKey({ name: 'PBKDF2', salt, iterations: it, hash: 'SHA-256' }, base, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  const ct = await subtle.encrypt({ name: 'AES-GCM', iv, additionalData: te.encode('vault:' + uid) }, k, raw);
  return { salt: b64(salt), it, iv: b64(iv), ct: b64(ct) };
}
const aes = raw => subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
const EC = { name: 'ECDH', namedCurve: 'P-256' };

(async () => {
  const pass = 'pässwörd 🔑', uid = 'u_TEST';
  const salt = bytes(16, 1), out = { pass, uid, pbkdf2: [] };
  for (const it of [1, 1000, 600000]) out.pbkdf2.push({ pass, salt: b64(salt), it, len: 32, key: b64(await pbkdf2(pass, salt, it)) });
  // RFC 7914, section 11: PBKDF2-HMAC-SHA256 ("passwd", "salt", 1 round, 64 bytes)
  const rfc = await pbkdf2('passwd', te.encode('salt'), 1, 512);
  if (hex(rfc) !== '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc49ca9cccf179b645991664b39d77ef317c71b845b1e30bd509112041d3a19783') throw new Error('rfc');
  out.pbkdf2.push({ pass: 'passwd', salt: b64(te.encode('salt')), it: 1, len: 64, key: b64(rfc) });

  const raw = bytes(32, 2), vsalt = bytes(16, 3), viv = bytes(12, 4);
  out.vaults = [
    { raw: b64(raw), rnd: b64([...raw, ...vsalt, ...viv]), doc: await vault(uid, pass, raw, vsalt, viv, 1000) },
    { raw: b64(raw), doc: await vault(uid, pass, raw, bytes(16, 5), bytes(12, 6), 600000) },
  ];

  // two people's message keys, as messages.js makes and stores them
  const A = await subtle.generateKey(EC, true, ['deriveKey', 'deriveBits']), B = await subtle.generateKey(EC, true, ['deriveKey', 'deriveBits']);
  const jwk = async kp => ({ priv: await subtle.exportKey('jwk', kp.privateKey), pub: await subtle.exportKey('jwk', kp.publicKey) });
  const ja = await jwk(A), jb = await jwk(B);
  ja.priv.key_ops = ['deriveKey']; jb.priv.key_ops = ['deriveKey'];
  const path_ = 'data/users/' + uid + '/dmkey', siv = bytes(12, 7);
  const sealedCt = await subtle.encrypt({ name: 'AES-GCM', iv: siv, additionalData: te.encode(path_) }, await aes(raw), te.encode(JSON.stringify(ja)));
  out.sealed = { key: b64(raw), path: path_, value: ja, doc: { v: 1, iv: b64(siv), ct: b64(sealedCt) } };

  const shared1 = await subtle.deriveBits({ name: 'ECDH', public: B.publicKey }, A.privateKey, 256);
  const shared2 = await subtle.deriveBits({ name: 'ECDH', public: A.publicKey }, B.privateKey, 256);
  if (b64(shared1) !== b64(shared2)) throw new Error('ecdh');
  const pk = await subtle.importKey('jwk', { kty: 'EC', crv: 'P-256', x: jb.pub.x, y: jb.pub.y, ext: true }, EC, false, []);
  const pv = await subtle.importKey('jwk', { ...ja.priv }, EC, false, ['deriveKey']);
  const k = await subtle.deriveKey({ name: 'ECDH', public: pk }, pv, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  const text = 'Salam 👋 عسلامة', miv = bytes(12, 8);
  const ct = await subtle.encrypt({ name: 'AES-GCM', iv: miv, additionalData: te.encode('uA>uB') }, k, te.encode(text));
  const flipped = new Uint8Array(ct.slice(0)); flipped[3] ^= 1; // a copy: a view would change ct too
  out.ecdh = { a: ja, b: jb, shared: b64(shared1), msg: { from: 'uA', to: 'uB', iv: b64(miv), ct: b64(ct), text }, flipped: b64(flipped) };

  // the same public key one step off the curve: WebCrypto refuses it
  const y = BigInt('0x' + Buffer.from(jb.pub.y, 'base64url').toString('hex')) + 1n;
  const offY = Buffer.from(y.toString(16).padStart(64, '0'), 'hex').toString('base64url');
  let refused = false;
  try { await subtle.importKey('jwk', { kty: 'EC', crv: 'P-256', x: jb.pub.x, y: offY, ext: true }, EC, false, []); } catch (e) { refused = true; }
  out.offCurve = { pub: { kty: 'EC', crv: 'P-256', x: jb.pub.x, y: offY }, refused };

  const file = path.join(__dirname, '..', 'test', 'fixtures', 'crypto_vectors.json');
  fs.writeFileSync(file, JSON.stringify(out, null, 1) + '\n');
  console.log('wrote', file, 'off-curve refused:', refused);
})().catch(e => { console.error(e); process.exit(1); });
