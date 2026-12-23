// The web app and the Flutter app on the same Firebase emulators, each with its own account, each reading
// what the other wrote in its own screens: W here (the web app in headless Chromium) and F on an Android
// emulator (integration_test/community_test.dart, a NAFAS_EMU build, which this script starts). Then each
// signs in with the other's account: a vault and a messages key made by the other app.
//   W signs up, joins, posts; writes to F once F's messages key is up; reads F's post, cheer, reply and answer;
//   signs out, signs in as F: F's messages open; signs out.
// See tools/firebase-test/README.md. Run: node tools/firebase-test/cross.cjs [--no-phone]
// (--no-phone: start the Flutter side yourself once this one says it is waiting.)
const { chromium } = require('playwright');
const { spawn } = require('child_process');
const path = require('path');

const ROOT = path.join(__dirname, '..', '..'), WWW = path.join(ROOT, 'app/src/main/assets/www');
const PORT = 8767, PROJECT = 'demo-nafas', BUCKET = 'demo-nafas.appspot.com';
const CONF = { apiKey: 'demo-key', projectId: PROJECT, appId: '1:1:web:1', storageBucket: BUCKET, emulators: { auth: '127.0.0.1:9099', firestore: '127.0.0.1:8080', storage: '127.0.0.1:9199' } };
// What integration_test/community_test.dart writes and reads: keep the two files the same.
const W = { email: 'wafa@cross.test', pass: 'cross-pass-w1', nick: 'Wafa' };
const F = { email: 'fares@cross.test', pass: 'cross-pass-f1', nick: 'Fares' };
const W_POST = 'Salam from the web 🌿', F_POST = 'Salam from the phone 💪';
const F_REPLY = 'Bravo from the phone', W_MSG = 'Ahla Fares, from the web', F_MSG = 'Choukran Wafa, from the phone';
// The phone side builds, installs and runs on an emulator without hardware help: its steps take minutes.
const LONG = 45 * 60e3, PHONE_DEVICE = process.env.NAFAS_DEVICE || 'emulator-5554';
const sleep = ms => new Promise(r => setTimeout(r, ms));
let failed = 0;
const check = (ok, what) => { console.log((ok ? 'ok   ' : 'FAIL ') + what); if (!ok) failed++; };
const until = (page, fn, arg, ms = 60e3) => page.waitForFunction(fn, arg, { timeout: ms, polling: 250 });

async function webApp(browser) {
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 1 });
  const now = Date.now();
  const profile = { quitAt: now - 3 * 864e5, perDay: 15, perPack: 20, packPrice: 9.5, currency: 'TND', lang: 'en', reasons: ['@health'], goal: null, updatedAt: now, seen: [] };
  await ctx.addInitScript(([conf, prof]) => {
    window.NAFAS_FIREBASE = conf;
    if (!localStorage.getItem('nafas.v1')) localStorage.setItem('nafas.v1', JSON.stringify({ profile: prof, events: [] }));
  }, [CONF, profile]);
  const page = await ctx.newPage();
  page.errs = [];
  page.on('console', m => { if (m.type() === 'error' && !/PERMISSION_DENIED|status of 40[034]/.test(m.text())) page.errs.push(m.text()); });
  page.on('pageerror', e => page.errs.push('pageerror ' + e.message));
  await page.goto(`http://127.0.0.1:${PORT}/index.html#community`);
  await until(page, () => typeof com !== 'undefined' && com.st !== 'loading' && com.st !== 'idle');
  await page.evaluate(() => { const b = document.querySelector('#partyGo'); if (b && !document.querySelector('#party').hidden) b.click(); state.profile.seen = C.unlocked(stats()); save(); });
  return page;
}
// Everything of a person's chat with uid opens, and the chat page shows it.
const readable = (page, uid, all, ms) => until(page, ([u, a]) => { const c = convos().find(x => x.uid === u); return !!c && a.every(w => c.msgs.some(m => textOf(m) === w)); }, [uid, all], ms);
async function chatShows(page, uid, all) {
  await page.evaluate(u => openView('chat', u), uid);
  await until(page, a => document.body.dataset.page === 'chat' && a.every(w => document.querySelector('#chMsgs').innerText.includes(w)), all);
}
async function signOut(page) {
  await page.evaluate(() => { location.hash = 'prefs'; });
  await until(page, () => !document.querySelector('#acPanel').hidden);
  await page.click('#acOut');
  await page.waitForLoadState('load');
  await until(page, () => typeof com !== 'undefined' && com.st === 'signin' && !document.querySelector('#acForm').hidden);
}

(async () => {
  await fetch(`http://127.0.0.1:9099/emulator/v1/projects/${PROJECT}/accounts`, { method: 'DELETE' });
  await fetch(`http://127.0.0.1:8080/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: 'DELETE' });
  const srv = spawn('python3', ['-m', 'http.server', String(PORT), '--bind', '127.0.0.1'], { cwd: WWW, stdio: 'ignore' });
  const browser = await chromium.launch();
  // The phone's side passed: flutter's summary, and the test's own last line, "ok".
  let phone = null, phoneDone = Promise.resolve(0), phoneOk = false, phoneEnd = false, webDone = false;
  if (!process.argv.includes('--no-phone')) {
    phone = spawn('flutter', ['test', 'integration_test/community_test.dart', '--dart-define=NAFAS_EMU=10.0.2.2', '-d', PHONE_DEVICE], { cwd: ROOT, stdio: ['ignore', 'pipe', 'pipe'] });
    const out = d => String(d).split(/\r?\n/).filter(l => l.trim()).forEach(l => {
      if (/All tests passed!/.test(l)) phoneOk = true;
      if (/(^|[\s:])ok$/.test(l.trim())) phoneEnd = true;
      console.log('[phone] ' + l);
    });
    phone.stdout.on('data', out); phone.stderr.on('data', out);
    phoneDone = new Promise(r => phone.on('exit', code => r(code)));
    // The phone stopped while the web side still waits for it: no point waiting.
    phone.on('exit', code => { if (!webDone && code !== 0) { console.log(`FAIL the phone's side stopped (exit ${code})`); browser.close().catch(() => {}); } });
  }
  await sleep(800);
  let page;
  try {
    // 1. W: a new account, a nickname, a post.
    page = await webApp(browser);
    await page.click('#acMode [data-m="up"]');
    await page.fill('#acEmail', W.email);
    await page.fill('#acPass', W.pass);
    await page.click('#acGo');
    await until(page, () => com.st === 'ready' && com.mineReady);
    await page.fill('#cmNick', W.nick);
    await page.click('#cmJoinBtn');
    await until(page, n => com.mine && com.mine.nick === n && dmk.ready && com.myDm && com.myDm.pub && com.myDm.pub.x === dmk.pubJ.x, W.nick);
    const wId = await page.evaluate(() => com.me);
    check(true, 'W signed up and joined: vault, messages key, nickname');
    await page.evaluate(() => { location.hash = 'create'; });
    await until(page, () => document.body.dataset.page === 'create' && !document.querySelector('#crForm').hidden);
    await page.fill('#crText', W_POST);
    await page.click('#crGo');
    await until(page, t => com.mine.posts.some(p => p.text === t) && document.body.dataset.page === 'community', W_POST);
    check(true, "W's post is up");

    // 2. F, made by the phone: its messages key, then a message to F.
    console.log('waiting for the phone (F)…');
    await until(page, () => Object.entries(com.dms).some(([u, d]) => u !== com.me && d.pub), null, LONG);
    const fId = await page.evaluate(() => Object.keys(com.dms).find(u => u !== com.me && com.dms[u].pub));
    await until(page, ([u, n]) => com.people[u] && com.people[u].nick === n, [fId, F.nick], LONG);
    check(true, `F's messages key and nickname, written by the phone (${F.nick})`);
    await page.evaluate(u => openView('chat', u), fId);
    await until(page, () => !document.querySelector('#chIn').disabled);
    await page.fill('#chIn', W_MSG);
    await page.click('#chForm button');
    await readable(page, fId, [W_MSG]);
    check(true, 'W wrote to F');

    // 3. What the phone wrote, in the web app's screens: F's post, the cheer and the reply on W's post, the answer.
    await page.evaluate(() => { location.hash = 'community'; });
    await until(page, w => document.querySelector('#cmFeed').innerText.includes(w), F_POST, LONG);
    check(true, "the feed shows F's post");
    const key = await page.evaluate(t => com.me + ':' + com.mine.posts.find(p => p.text === t).id, W_POST);
    await until(page, ([k, r]) => com.items[k] && com.items[k].hearts === 1 && com.items[k].replies.some(x => x.text === r), [key, F_REPLY], LONG);
    await until(page, r => document.querySelector('#cmFeed').innerText.includes(r), F_REPLY);
    check(true, "W's post shows F's cheer and reply");
    await readable(page, fId, [W_MSG, F_MSG], LONG);
    await chatShows(page, fId, [W_MSG, F_MSG]);
    check(true, "F's answer, sealed by the phone, opens and shows");

    // 4. Signed out, then in as F: the vault and the messages key the phone made open; F's messages too.
    await signOut(page);
    check(true, 'W signed out');
    await page.click('#acMode [data-m="in"]');
    await page.fill('#acEmail', F.email);
    await page.fill('#acPass', F.pass);
    await page.click('#acGo');
    await until(page, () => com.st === 'ready' && dmk.ready && com.mineReady);
    check(await page.evaluate(([u, n]) => com.me === u && com.mine.nick === n && com.myDm.pub.x === dmk.pubJ.x, [fId, F.nick]), "signed in as F, made by the phone: its vault and messages key open");
    await readable(page, wId, [W_MSG, F_MSG]);
    await chatShows(page, wId, [W_MSG, F_MSG]);
    check(true, "F's messages open with the phone's key");
    await signOut(page);
    check(true, 'F signed out');
    const errs = page.errs;
    check(errs.length === 0, 'no console errors' + (errs.length ? ':\n  ' + errs.slice(0, 10).join('\n  ') : ''));
    webDone = true;
  } catch (e) {
    failed++;
    console.log('FAIL ' + (e && e.stack || e));
    if (page) console.log('  page:', await page.evaluate(() => ({ view: document.body.dataset.page, st: com.st, me: com.me, toast: (document.querySelector('#toast') || {}).textContent })).catch(x => String(x)));
    if (phone) phone.kill();
  } finally {
    webDone = true;
    await browser.close().catch(() => {});
    const code = await phoneDone;
    if (phone) check(code === 0 && phoneOk && phoneEnd, `the phone's side ended ok (exit ${code})`);
    srv.kill();
    console.log(failed ? `FAIL ${failed}` : 'ok');
    process.exit(failed ? 1 : 0);
  }
})();
