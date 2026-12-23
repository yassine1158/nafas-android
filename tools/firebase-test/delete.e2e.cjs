// End-to-end: the website's delete page (tools/site) in headless Chromium against the Firebase emulators.
// A person with pictures and every kind of doc; a wrong password and a Cancel delete nothing; Yes deletes the
// pictures, the docs and the account, and leaves everyone else's; a second try finds no account; "Forgot your
// password?" sends the reset email. No request may leave for Google's servers. Screenshots → tools/shots/site-*.png
// Run (emulators started with npm run emulators, tools/site installed with npm ci): npm run delete
const { chromium } = require('playwright');
const http = require('http');
const fs = require('fs'), os = require('os'), path = require('path');
const { build } = require('../site/build.cjs');

const ROOT = path.join(__dirname, '..', '..'), SHOTS = path.join(ROOT, 'tools/shots');
const PORT = 8767, PROJECT = 'demo-nafas', BUCKET = 'demo-nafas.appspot.com';
const AUTH = 'http://127.0.0.1:9099', STORE = `http://127.0.0.1:9199/v0/b/${BUCKET}/o`;
const FS = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents`;
const EMU = {
  conf: { apiKey: 'demo-key', authDomain: `${PROJECT}.firebaseapp.com`, projectId: PROJECT, storageBucket: BUCKET, appId: '1:1:web:1' },
  auth: AUTH, firestore: ['127.0.0.1', 8080], storage: ['127.0.0.1', 9199],
};
let failed = 0;
const check = (ok, what) => { console.log((ok ? 'ok   ' : 'FAIL ') + what); if (!ok) failed++; };
const owner = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };
const json = async (r) => ({ status: r.status, body: await r.json().catch(() => null) });

async function signUp(email, pass) {
  const r = await json(await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify({ email, password: pass, returnSecureToken: true }),
  }));
  if (r.status !== 200) throw new Error(`sign up ${email}: ${JSON.stringify(r.body)}`);
  return { uid: r.body.localId, token: r.body.idToken };
}

const str = (v) => ({ stringValue: v });
async function putDoc(p, fields) {
  const r = await fetch(`${FS}/${p}`, { method: 'PATCH', headers: owner, body: JSON.stringify({ fields }) });
  if (r.status !== 200) throw new Error(`write ${p}: ${r.status} ${await r.text()}`);
}
const hasDoc = async (p) => (await fetch(`${FS}/${p}`, { headers: owner })).status === 200;

async function upload(who, name) {
  const r = await fetch(`${STORE}?uploadType=media&name=${encodeURIComponent(`u/${who.uid}/${name}`)}`, {
    method: 'POST', headers: { Authorization: `Firebase ${who.token}`, 'Content-Type': 'image/jpeg' },
    body: Buffer.from([0xff, 0xd8, 0xff, 0xd9]),
  });
  if (r.status !== 200) throw new Error(`upload ${name}: ${r.status} ${await r.text()}`);
}
const hasPicture = async (uid, name) => (await fetch(`${STORE}/${encodeURIComponent(`u/${uid}/${name}`)}?alt=media`)).status === 200;

/** A person of the community with a profile picture, a post's and a story's, and every doc the app writes. */
async function person(email, pass, nick) {
  const who = { ...(await signUp(email, pass)), email };
  const u = who.uid;
  for (const n of ['avatar0001', 'post00001', 'story0001']) await upload(who, n);
  await putDoc(`feed/${u}`, {
    nick: str(nick), av: str(`${u}_avatar0001`),
    posts: { arrayValue: { values: [{ mapValue: { fields: { id: str('p1'), text: str('Day 3'), img: str(`${u}_post00001`) } } }] } },
    stories: { arrayValue: { values: [{ mapValue: { fields: { id: str('s1'), img: str(`${u}_story0001`) } } }] } },
  });
  for (const p of [`dm/${u}`, `apply/${u}`, `reports/${u}`, `data/users/${u}/dmkey`, `vault/${u}`]) await putDoc(p, { v: str('x') });
  return who;
}
const docsOf = (u) => [`feed/${u}`, `dm/${u}`, `apply/${u}`, `reports/${u}`, `data/users/${u}/dmkey`, `vault/${u}`];

/** Serves [dir] on PORT. */
function serve(dir) {
  const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.svg': 'image/svg+xml', '.ttf': 'font/ttf' };
  const server = http.createServer((req, res) => {
    const f = path.join(dir, decodeURIComponent(new URL(req.url, 'http://x').pathname).replace(/^\/+/, '') || 'index.html');
    if (!f.startsWith(dir) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream' });
    fs.createReadStream(f).pipe(res);
  });
  return new Promise((ok) => server.listen(PORT, '127.0.0.1', () => ok(server)));
}

(async () => {
  const out = fs.mkdtempSync(path.join(os.tmpdir(), 'nafas-site-'));
  const site = build({ out });
  const t = (lang, k) => site.strings[lang][k];
  const server = await serve(out);
  fs.mkdirSync(SHOTS, { recursive: true });
  const stamp = Date.now().toString(36);
  const amel = await person(`amel.${stamp}@nafas.test`, 'password-amel', 'Amel');
  const sami = await person(`sami.${stamp}@nafas.test`, 'password-sami', 'Sami');

  const browser = await chromium.launch();
  const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, locale: 'ar-TN' });
  await ctx.addInitScript((emu) => { window.NAFAS_EMU = emu; }, EMU);
  const page = await ctx.newPage();
  const errs = [], hosts = new Set();
  page.on('pageerror', (e) => errs.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error' && !/status of 400/.test(m.text())) errs.push(m.text()); });
  page.on('request', (r) => hosts.add(new URL(r.url()).host));
  let answer = 'dismiss';
  const asked = [];
  page.on('dialog', async (d) => { asked.push(d.message()); await (answer === 'accept' ? d.accept() : d.dismiss()); });

  await page.goto(`http://127.0.0.1:${PORT}/delete.html`);
  await page.waitForFunction(() => !document.querySelector('article.l:not([hidden]) button.danger').disabled);
  const lang = await page.evaluate(() => [document.documentElement.lang, document.documentElement.dir]);
  check(lang[0] === 'aeb' && lang[1] === 'rtl', `a visitor from Tunisia reads Tunisian, right to left (${lang})`);
  // The test reads English: pick it as a visitor would.
  await page.selectOption('#lang', 'en');
  const form = 'article.l[data-l="en"] form.del';
  const msg = () => page.textContent(`${form} .msg`);
  const submit = async (email, pass) => {
    await page.fill(`${form} input[type=email]`, email);
    await page.fill(`${form} input[type=password]`, pass);
    await page.click(`${form} button.danger`);
    await page.waitForFunction((f) => !document.querySelector(`${f} button.danger`).disabled, form);
  };
  const all = async (who, want, what) => {
    const docs = await Promise.all(docsOf(who.uid).map(hasDoc));
    const pics = await Promise.all(['avatar0001', 'post00001', 'story0001'].map((n) => hasPicture(who.uid, n)));
    check([...docs, ...pics].every((x) => x === want), `${what} (docs ${docs}, pictures ${pics})`);
  };
  await all(amel, true, 'before: her docs and pictures are there');

  await submit(amel.email, 'wrong-password');
  check((await msg()) === t('en', 'web.gone'), `a wrong password: "${await msg()}"`);
  check(asked.length === 0, 'no question before the password is right');
  await all(amel, true, 'a wrong password deletes nothing');

  await submit(amel.email, 'password-amel');
  check(asked.length === 1 && asked[0] === `${t('en', 'del.askT')}\n\n${t('en', 'del.ask')}`, 'the right password: the question');
  check((await msg()) === '', 'Cancel: nothing said');
  await all(amel, true, 'Cancel deletes nothing');

  answer = 'accept';
  await submit(amel.email, 'password-amel');
  check((await msg()) === t('en', 'del.done'), `Yes: "${await msg()}"`);
  await all(amel, false, 'her docs and pictures are gone');
  await page.screenshot({ path: path.join(SHOTS, 'site-deleted.png') });
  await all(sami, true, "someone else's docs and pictures stay");
  const again = await json(await fetch(`${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-key`, {
    method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email: amel.email, password: 'password-amel', returnSecureToken: true }),
  }));
  check(again.status === 400, 'her account is gone: signing in fails');
  await submit(amel.email, 'password-amel');
  check((await msg()) === t('en', 'web.gone'), 'a second try: no account has this email and password');
  check(asked.length === 2, 'and no question');

  await page.fill(`${form} input[type=email]`, sami.email);
  await page.click(`${form} button.forgot`);
  await page.waitForFunction((f) => !document.querySelector(`${f} button.forgot`).disabled, form);
  check((await msg()) === t('en', 'acc.resetSent'), 'Forgot your password: the reset email is on its way');
  const codes = await json(await fetch(`${AUTH}/emulator/v1/projects/${PROJECT}/oobCodes`));
  check(codes.body.oobCodes.some((c) => c.email === sami.email && c.requestType === 'PASSWORD_RESET'),
    'the emulator holds a reset code for that email');

  await page.selectOption('#lang', 'ar');
  await page.screenshot({ path: path.join(SHOTS, 'site-delete-ar.png'), fullPage: true });
  const away = [...hosts].filter((h) => !/^127\.0\.0\.1(:\d+)?$/.test(h));
  check(away.length === 0, `no request left this computer (${away.join(', ') || 'none'})`);
  check(errs.length === 0, `no errors on the page${errs.length ? ': ' + errs.join(' | ') : ''}`);

  await browser.close();
  server.close();
  fs.rmSync(out, { recursive: true, force: true });
  console.log(failed ? `${failed} FAILED` : 'all ok');
  process.exit(failed ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
