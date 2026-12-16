// End-to-end: the real app in headless Chromium, two people, against the Firebase emulators.
// Sign up, join, post (text + photo), cheer, reply, follow, an encrypted message both ways,
// sign out and back in, a password change, the owner's moderation page. Screenshots → tools/shots/fb-*.png
// See tools/firebase-test/README.md. Run: node tools/firebase-test/e2e.cjs
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const fs = require('fs'), path = require('path');

const ROOT = path.join(__dirname, '..', '..'), WWW = path.join(ROOT, 'app/src/main/assets/www'), SHOTS = path.join(ROOT, 'tools/shots');
const PORT = 8766, PROJECT = 'demo-nafas', BUCKET = 'demo-nafas.appspot.com';
const FS = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents`;
const CONF = { apiKey: 'demo-key', projectId: PROJECT, appId: '1:1:web:1', storageBucket: BUCKET, emulators: { auth: '127.0.0.1:9099', firestore: '127.0.0.1:8080', storage: '127.0.0.1:9199' } };
const sleep = ms => new Promise(r => setTimeout(r, ms));
let failed = 0;
const check = (ok, what) => { console.log((ok ? 'ok   ' : 'FAIL ') + what); if (!ok) failed++; };
const admin = (url, opt = {}) => fetch(url, { ...opt, headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json', ...(opt.headers || {}) } });

async function person(browser, lang, tag) {
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2 });
  const now = Date.now();
  const profile = { quitAt: now - 3 * 864e5, perDay: 15, perPack: 20, packPrice: 9.5, currency: 'TND', lang, reasons: ['@health'], goal: { name: 'Bike', price: 600 }, updatedAt: now, seen: [] };
  await ctx.addInitScript(([conf, prof]) => {
    window.NAFAS_FIREBASE = conf;
    if (!localStorage.getItem('nafas.v1')) localStorage.setItem('nafas.v1', JSON.stringify({ profile: prof, events: [{ id: 'e1', type: 'pledge', at: prof.updatedAt }] }));
  }, [CONF, profile]);
  const page = await ctx.newPage();
  page.errs = []; page.hosts = new Set();
  page.on('console', m => { if (m.type() === 'error' && !/PERMISSION_DENIED|status of 40[034]/.test(m.text())) page.errs.push(`[${tag}] ${m.text()}`); });
  page.on('pageerror', e => page.errs.push(`[${tag}] pageerror ${e.message}`));
  page.on('request', r => page.hosts.add(new URL(r.url()).host));
  await page.goto(`http://127.0.0.1:${PORT}/index.html#community`);
  await page.waitForFunction(() => typeof com !== 'undefined' && com.st !== 'loading' && com.st !== 'idle', null, { timeout: 30000 });
  await page.evaluate(() => { const b = document.querySelector('#partyGo'); if (b && !document.querySelector('#party').hidden) b.click(); state.profile.seen = C.unlocked(stats()); save(); });
  return page;
}
const shot = (page, name) => page.screenshot({ path: path.join(SHOTS, `fb-${name}.png`) });
const until = (page, fn, arg, ms = 30000) => page.waitForFunction(fn, arg, { timeout: ms });

async function signUp(page, email, pass, nick) {
  await page.fill('#acEmail', email);
  await page.fill('#acPass', pass);
  await page.click('#acGo');
  await until(page, () => com.st === 'ready' && com.mineReady);
  await page.fill('#cmNick', nick);
  await page.click('#cmJoinBtn');
  await until(page, n => com.mine && com.mine.nick === n, nick);
  await until(page, () => dmk.ready && com.myDm && com.myDm.pub && com.myDm.pub.x === dmk.pubJ.x);
}
async function post(page, text, file) {
  await page.evaluate(() => { location.hash = 'create'; });
  await until(page, () => document.body.dataset.page === 'create' && !document.querySelector('#crForm').hidden);
  if (file) { await until(page, () => !document.querySelector('#crPick').hidden); await page.setInputFiles('#crFile', file); }
  await page.fill('#crText', text);
  await page.evaluate(() => { com.lastPost = 0; }); // the app waits 20 s between two posts
  await page.click('#crGo');
  await until(page, t => com.mine.posts.some(p => p.text === t) && document.body.dataset.page === 'community', text);
}
async function signIn(page, email, pass) {
  await until(page, () => com.st === 'signin');
  await page.click('#acMode [data-m="in"]');
  await page.fill('#acEmail', email);
  await page.fill('#acPass', pass);
  await page.click('#acGo');
  await until(page, () => com.st === 'ready' && dmk.ready);
}

(async () => {
  fs.mkdirSync(SHOTS, { recursive: true });
  for (const p of ['accounts']) await fetch(`http://127.0.0.1:9099/emulator/v1/projects/${PROJECT}/${p}`, { method: 'DELETE' });
  await fetch(`http://127.0.0.1:8080/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
  const srv = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1'], { cwd: WWW, stdio: 'ignore' });
  await sleep(800);
  const browser = await chromium.launch();
  let A, B;
  try {
    // 1. Yassine (Derja) signs up, joins, posts text and a photo
    A = await person(browser, 'aeb', 'A');
    check(await A.evaluate(() => com.st === 'signin' && !document.querySelector('#acForm').hidden), 'not signed in: the account card shows');
    await shot(A, 'aeb-signin');
    await A.click('#acGo');
    check(await A.evaluate(() => document.querySelector('#acMsg').textContent === t('acc.badEmail')), 'empty email: asks to check it');
    await signUp(A, 'yassine@example.com', 'nafas-pass-1', 'Yassine');
    const aId = await A.evaluate(() => com.me);
    await post(A, 'Nhar 3 bla dokhkhan 💪');
    await post(A, 'First run', path.join(WWW, 'img/run.jpg'));
    const img = await A.evaluate(() => com.mine.posts.find(p => p.text === 'First run').img);
    check(/^[A-Za-z0-9]+_[a-z0-9]{8,40}$/.test(img || ''), 'photo uploaded with an id <uid>_<name>: ' + img);
    await A.evaluate(() => { location.hash = 'community'; });
    await until(A, () => [...document.querySelectorAll('#cmFeed img')].some(i => i.complete && i.naturalWidth > 0));
    check(true, 'photo shows in the feed from Storage');
    await shot(A, 'aeb-feed');

    // 2. Sami (English) signs up, sees the posts, cheers, replies, follows, writes a message
    B = await person(browser, 'en', 'B');
    await signUp(B, 'sami@example.com', 'nafas-pass-2', 'Sami');
    const bId = await B.evaluate(() => com.me);
    await until(B, () => com.feed.length >= 2);
    check(true, 'B sees A\'s two posts');
    const key = await B.evaluate(() => com.feed.find(p => p.text === 'First run').key);
    await B.evaluate(k => { writeMine(d => { d.hearts.push(k); d.replies.push({ id: C.uid(), to: k, at: Date.now(), text: 'Bravo!' }); d.last = Date.now(); return d; }); }, key);
    await B.evaluate(uid => toggleFollow(uid), aId);
    await until(B, uid => isFollowing(uid), aId);
    await until(A, k => com.items[k] && com.items[k].hearts === 1 && com.items[k].replies.length === 1, key);
    check(true, 'A sees the cheer and the reply');
    await until(A, uid => com.people[com.me] && com.people[com.me].followers.some(f => f.u === uid), bId);
    check(true, 'A sees the new follower');
    await B.evaluate(uid => openView('chat', uid), aId);
    await until(B, () => !document.querySelector('#chIn').disabled);
    await B.fill('#chIn', 'Ahla Yassine, courage!');
    await B.click('#chForm button');
    await until(A, uid => convos().some(c => c.uid === uid && c.msgs.some(m => textOf(m) === 'Ahla Yassine, courage!')), bId);
    check(true, 'A decrypts B\'s message');
    await A.evaluate(uid => openView('chat', uid), bId);
    await A.fill('#chIn', 'Choukran Sami 🙏');
    await A.click('#chForm button');
    await until(B, uid => convos().some(c => c.uid === uid && c.msgs.some(m => textOf(m) === 'Choukran Sami 🙏')), aId);
    check(true, 'B decrypts A\'s answer');
    await shot(A, 'aeb-chat');
    await B.evaluate(() => { location.hash = 'community'; });
    await sleep(500);
    await shot(B, 'en-feed');

    // 3. What the server holds: ciphertext only
    const dmB = await (await admin(`${FS}/dm/${bId}`)).json();
    const raw = JSON.stringify(dmB);
    check(raw.includes('"ct"') && !raw.includes('courage'), 'dm/<B> holds only ciphertext');
    const key1 = await (await admin(`${FS}/data/users/${aId}/dmkey`)).json();
    check(Object.keys(key1.fields || {}).sort().join() === 'ct,iv,v' && !JSON.stringify(key1).includes('"d"'), 'data/users/<A>/dmkey is sealed (v, iv, ct), no private key in clear');
    const vaultA = await (await admin(`${FS}/vault/${aId}`)).json();
    check(Object.keys(vaultA.fields || {}).sort().join() === 'ct,it,iv,salt', 'vault/<A> holds the password-locked key');

    // 4. Settings → account → sign out, then sign in again: old messages still open
    await A.evaluate(() => { location.hash = 'prefs'; });
    await until(A, () => !document.querySelector('#acPanel').hidden);
    check(await A.evaluate(() => document.querySelector('#acWho').textContent.includes('yassine@example.com')), 'Settings shows the signed-in email');
    await A.evaluate(() => document.querySelector('#acPanel').scrollIntoView({ block: 'center' }));
    await shot(A, 'aeb-prefs');
    await A.click('#acOut');
    await A.waitForLoadState('load');
    await until(A, () => typeof com !== 'undefined' && com.st === 'signin');
    check(await A.evaluate(() => localStorage.getItem('nafas.v1') !== null && !!state.profile), 'sign out keeps the quit progress (nafas.v1)');
    await signIn(A, 'yassine@example.com', 'nafas-pass-1');
    await until(A, uid => convos().some(c => c.uid === uid && c.msgs.some(m => textOf(m) === 'Ahla Yassine, courage!')), bId);
    check(true, 'after signing in again, old messages still open');
    await until(A, () => com.mineReady && com.myDmReady); // docs an open list already holds must still get confirmed
    await post(A, 'Back again');
    await A.evaluate(uid => sendDm(uid, 'Rja3t'), bId);
    await until(B, uid => convos().some(c => c.uid === uid && c.msgs.some(m => textOf(m) === 'Rja3t')), aId);
    check(true, 'after signing in again, posting and messaging work');

    // 5. Wrong password, then a password change (as after a reset): new vault, old messages locked, new ones work
    await A.evaluate(() => backend.account.signOut().then(() => location.reload()));
    await A.waitForLoadState('load');
    await until(A, () => typeof com !== 'undefined' && com.st === 'signin');
    await A.click('#acMode [data-m="in"]');
    await A.fill('#acEmail', 'yassine@example.com');
    await A.fill('#acPass', 'wrong-password');
    await A.click('#acGo');
    await until(A, () => document.querySelector('#acMsg').textContent === t('acc.badLogin'));
    check(true, 'wrong password: says so');
    await shot(A, 'aeb-badlogin');
    const oldX = await B.evaluate(uid => com.dms[uid].pub.x, aId);
    await fetch(`http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:update?key=demo-key`, { method: 'POST', headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' }, body: JSON.stringify({ localId: aId, password: 'nafas-pass-new' }) });
    await A.fill('#acPass', 'nafas-pass-new');
    await A.click('#acGo');
    await until(A, () => com.st === 'ready' && dmk.ready);
    await until(A, uid => convos().some(c => c.uid === uid && c.msgs.length && dmk.plain.has(uid + ':' + c.msgs[0].id)), bId);
    check(await A.evaluate(uid => convos().find(c => c.uid === uid).msgs.filter(m => m.from === uid).every(m => textOf(m) === null), bId), 'after a password reset, older messages are locked');
    await until(B, ([uid, x]) => com.dms[uid] && com.dms[uid].pub && com.dms[uid].pub.x !== x, [aId, oldX]);
    check(true, 'B sees A\'s new public key');
    await B.evaluate(uid => sendDm(uid, 'New key test'), aId);
    await until(A, uid => convos().some(c => c.uid === uid && c.msgs.some(m => textOf(m) === 'New key test')), bId);
    check(true, 'new messages work with the new key');

    // 6. The owner: owners/<A> made by hand → moderation page
    await admin(`${FS}/owners/${aId}`, { method: 'PATCH', body: JSON.stringify({ fields: { at: { integerValue: String(Date.now()) } } }) });
    await A.reload();
    await until(A, () => com.st === 'ready' && com.owner);
    await A.evaluate(() => { location.hash = 'me'; });
    await until(A, () => !document.querySelector('#meMod').hidden);
    await A.evaluate(() => { location.hash = 'mod'; });
    await until(A, () => document.body.dataset.page === 'mod');
    const okMod = await A.evaluate(() => writeMod(m => { m.doctors[com.me] = { name: 'Dr Yassine', spec: 'GP' }; return m; }));
    check(okMod === true, 'the owner can verify a doctor (writes mod/state)');
    const okBad = await B.evaluate(() => com.db.doc('mod/state').set({ hidden: [], banned: [], doctors: {} }).then(() => 'written', e => e.code));
    check(okBad === 'not_granted', 'someone else writing mod/state is refused with not_granted: ' + okBad);
    const okOther = await B.evaluate(uid => com.db.doc('feed/' + uid).set({}).then(() => 'written', e => e.code), aId);
    check(okOther === 'not_granted', 'writing someone else\'s feed doc is refused');

    // 7. Network: only the emulators, the page itself and Google Fonts
    const hosts = new Set([...A.hosts, ...B.hosts]);
    check(![...hosts].some(h => /apis\.google\.com|firebaseapp\.com|gstatic\.com\/firebasejs/.test(h)), 'no apis.google.com / firebaseapp.com / CDN loads: ' + [...hosts].join(' '));
    const errs = [...A.errs, ...B.errs];
    check(errs.length === 0, 'no console errors' + (errs.length ? ':\n  ' + errs.slice(0, 10).join('\n  ') : ''));
  } catch (e) {
    failed++;
    console.log('FAIL ' + (e && e.stack || e));
    for (const p of [A, B].filter(Boolean)) {
      console.log('  page:', await p.evaluate(() => ({ view: document.body.dataset.page, st: com.st, toast: (document.querySelector('#toast') || {}).textContent, assets: !!com.assets, me: com.me, dmk: dmk.ready && dmk.pubJ.x.slice(0, 8), myPub: com.myDm && com.myDm.pub && com.myDm.pub.x.slice(0, 8), dms: Object.fromEntries(Object.entries(com.dms).map(([k, v]) => [k.slice(0, 6), v.pub && v.pub.x.slice(0, 8)])) })).catch(x => String(x)));
      if (p.errs.length) console.log('  ' + p.errs.join('\n  '));
    }
  } finally {
    await browser.close();
    srv.kill();
  }
  console.log(failed ? `${failed} failed` : 'all passed');
  process.exit(failed ? 1 : 0);
})();
