// Tests firebase/firestore.rules and firebase/storage.rules against the Firebase emulators.
// See tools/firebase-test/README.md. Run: node --test tools/firebase-test/rules.test.cjs
const { test, before, after, beforeEach } = require('node:test');
const fs = require('fs'), path = require('path');
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');

const dir = path.join(__dirname, '..', '..', 'firebase');
let env;
const now = Date.now();
const feed = (o = {}) => ({ nick: 'Sami', last: now, bio: '', av: '', since: 0, posts: [{ id: 'p1', at: now, text: 'Day 1', img: null, mood: null, day: 1 }], stories: [], follow: [], replies: [], hearts: [], ...o });
const dm = (o = {}) => ({ pub: { kty: 'EC', crv: 'P-256', x: 'abc', y: 'def' }, out: [{ id: 'm1', to: 'bob', at: now, iv: 'aaaa', ct: 'bbbb' }], ...o });
const sealed = { v: 1, iv: 'AAAAAAAAAAAAAAAA', ct: 'Y2lwaGVydGV4dA==' };
const vault = { salt: 'c2FsdHNhbHRzYWx0c2FsdA==', it: 600000, iv: 'AAAAAAAAAAAAAAAA', ct: 'Y2lwaGVydGV4dA==' };
const jpeg = Buffer.from([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-nafas',
    firestore: { rules: fs.readFileSync(path.join(dir, 'firestore.rules'), 'utf8'), host: '127.0.0.1', port: 8080 },
    storage: { rules: fs.readFileSync(path.join(dir, 'storage.rules'), 'utf8'), host: '127.0.0.1', port: 9199 },
  });
});
after(async () => { if (env) await env.cleanup(); });
beforeEach(async () => {
  await env.clearFirestore();
  // alice moderates
  await env.withSecurityRulesDisabled(async c => { await c.firestore().doc('owners/alice').set({ at: now }); });
});
const db = uid => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).firestore();
const st = uid => (uid ? env.authenticatedContext(uid) : env.unauthenticatedContext()).storage();

test('feed: each person writes only their own doc, everyone signed in reads', async () => {
  await assertSucceeds(db('bob').doc('feed/bob').set(feed()));
  await assertFails(db('bob').doc('feed/carol').set(feed()));
  await assertSucceeds(db('carol').doc('feed/bob').get());
  await assertSucceeds(db('carol').collection('feed').orderBy('last', 'desc').limit(120).get());
  await assertFails(db(null).doc('feed/bob').get());
  await assertSucceeds(db('bob').doc('feed/bob').delete());
  await assertFails(db('carol').doc('feed/bob').delete());
});
test('feed: shape and sizes', async () => {
  await assertFails(db('bob').doc('feed/bob').set({ ...feed(), extra: 1 }));
  await assertFails(db('bob').doc('feed/bob').set(feed({ nick: 'x'.repeat(25) })));
  await assertFails(db('bob').doc('feed/bob').set(feed({ posts: Array.from({ length: 26 }, (_, i) => ({ id: 'p' + i })) })));
  const { hearts, ...noHearts } = feed();
  await assertFails(db('bob').doc('feed/bob').set(noHearts));
  await assertSucceeds(db('bob').doc('feed/bob').set(feed({ nick: 'سامي ✨', bio: 'b'.repeat(150), av: 'bob_lq3k0abc123' })));
});
test('dm: own doc only, shape checked', async () => {
  await assertSucceeds(db('bob').doc('dm/bob').set(dm()));
  await assertSucceeds(db('bob').doc('dm/bob').set(dm({ pub: null, out: [] })));
  await assertFails(db('bob').doc('dm/carol').set(dm()));
  await assertFails(db('bob').doc('dm/bob').set({ ...dm(), text: 'plain' }));
  await assertFails(db('bob').doc('dm/bob').set(dm({ pub: { kty: 'EC', crv: 'P-256', x: 'a', y: 'b', d: 'PRIVATE' } })));
  await assertSucceeds(db('carol').collection('dm').get());
  await assertFails(db(null).collection('dm').get());
});
test('mod/state: everyone reads, only the owner writes', async () => {
  const m = { hidden: ['bob:p1'], banned: [], doctors: { carol: { name: 'Dr Carol', spec: 'Pulmonology' } } };
  await assertSucceeds(db('alice').doc('mod/state').set(m));
  await assertFails(db('bob').doc('mod/state').set(m));
  await assertFails(db('alice').doc('mod/other').set(m));
  await assertSucceeds(db('bob').doc('mod/state').get());
});
test('banned people can read but not write', async () => {
  await assertSucceeds(db('alice').doc('mod/state').set({ hidden: [], banned: ['bob'], doctors: {} }));
  await assertFails(db('bob').doc('feed/bob').set(feed()));
  await assertFails(db('bob').doc('dm/bob').set(dm()));
  await assertSucceeds(db('bob').doc('feed/carol').get());
  await assertSucceeds(db('carol').doc('feed/carol').set(feed()));
});
test('apply and reports: written by the person, seen by them and the owner', async () => {
  const a = { name: 'Dr Bob', spec: 'GP', country: 'Tunisia', reg: '12345', at: now };
  await assertSucceeds(db('bob').doc('apply/bob').set(a));
  await assertFails(db('bob').doc('apply/carol').set(a));
  await assertFails(db('bob').doc('apply/bob').set({ ...a, verified: true }));
  await assertSucceeds(db('alice').doc('apply/bob').get());
  await assertSucceeds(db('alice').collection('apply').get());
  await assertFails(db('carol').doc('apply/bob').get());
  await assertFails(db('carol').collection('apply').get());
  await assertSucceeds(db('alice').doc('apply/bob').delete());
  await assertSucceeds(db('bob').doc('reports/bob').set({ keys: ['carol:p1'], at: now }));
  await assertSucceeds(db('alice').collection('reports').get());
  await assertFails(db('carol').doc('reports/bob').get());
});
test('owners: read your own, nobody writes', async () => {
  await assertSucceeds(db('alice').doc('owners/alice').get());
  await assertSucceeds(db('bob').doc('owners/bob').get());
  await assertFails(db('bob').doc('owners/alice').get());
  await assertFails(db('bob').doc('owners/bob').set({ at: now }));
});
test('vault and private data: only the person, private data only encrypted', async () => {
  await assertSucceeds(db('bob').doc('vault/bob').set(vault));
  await assertFails(db('carol').doc('vault/bob').get());
  await assertFails(db('carol').doc('vault/bob').set(vault));
  await assertFails(db('bob').doc('vault/bob').set({ ...vault, it: 1000 }));
  await assertSucceeds(db('bob').doc('data/users/bob/dmkey').set(sealed));
  await assertSucceeds(db('bob').doc('data/users/bob/dmkey').get());
  await assertSucceeds(db('bob').doc('data/users/bob/lists/events/e1').set(sealed));
  await assertFails(db('bob').doc('data/users/bob/dmkey').set({ priv: { d: 'secret' }, pub: {} }));
  await assertFails(db('carol').doc('data/users/bob/dmkey').get());
  await assertFails(db('carol').doc('data/users/bob/dmkey').set(sealed));
  await assertFails(db('alice').doc('data/users/bob/dmkey').get()); // the owner too
});
test('storage: pictures go in your own folder, anyone can view them', async () => {
  await assertSucceeds(st('bob').ref('u/bob/lq3k0abc123').put(jpeg, { contentType: 'image/jpeg' }));
  await assertSucceeds(st(null).ref('u/bob/lq3k0abc123').getMetadata());
  await assertFails(st('carol').ref('u/bob/lq3k0zzz999').put(jpeg, { contentType: 'image/jpeg' }));
  await assertFails(st('bob').ref('u/bob/lq3k0abc124').put(jpeg, { contentType: 'image/png' }));
  await assertFails(st('bob').ref('u/bob/Bad_Name').put(jpeg, { contentType: 'image/jpeg' }));
  await assertFails(st('bob').ref('u/bob/lq3k0abc125').put(Buffer.alloc(3 * 1024 * 1024 + 1), { contentType: 'image/jpeg' }));
  await assertFails(st('carol').ref('u/bob/lq3k0abc123').delete());
  await assertSucceeds(st('bob').ref('u/bob/lq3k0abc123').delete());
});
test('storage: only you list your own folder (to delete every picture with the account)', async () => {
  await assertSucceeds(st('bob').ref('u/bob/lq3k0abc123').put(jpeg, { contentType: 'image/jpeg' }));
  const mine = await assertSucceeds(st('bob').ref('u/bob').listAll());
  if (mine.items.map(r => r.fullPath).join() !== 'u/bob/lq3k0abc123') throw new Error('listed ' + mine.items.map(r => r.fullPath));
  await assertFails(st('carol').ref('u/bob').listAll());
  await assertFails(st(null).ref('u/bob').listAll());
  await assertFails(st('bob').ref('u').listAll());
  await assertFails(st('bob').ref('').listAll());
});
test('a person deletes all their docs and pictures; not someone else\'s', async () => {
  await env.withSecurityRulesDisabled(async c => {
    const f = c.firestore();
    for (const u of ['bob', 'carol']) {
      await f.doc(`feed/${u}`).set(feed());
      await f.doc(`dm/${u}`).set(dm());
      await f.doc(`apply/${u}`).set({ name: 'Dr X', spec: 'GP', country: 'TN', reg: '1', at: now });
      await f.doc(`reports/${u}`).set({ keys: [], at: now });
      await f.doc(`data/users/${u}/dmkey`).set(sealed);
      await f.doc(`vault/${u}`).set(vault);
    }
  });
  const paths = u => [`feed/${u}`, `dm/${u}`, `apply/${u}`, `reports/${u}`, `data/users/${u}/dmkey`, `vault/${u}`];
  for (const p of paths('carol')) await assertFails(db('bob').doc(p).delete());
  for (const p of paths('bob')) await assertSucceeds(db('bob').doc(p).delete());
  await assertFails(db('bob').doc('owners/bob').delete());
  await assertFails(db('bob').doc('mod/state').delete());
});
