/* The data move's first half (assets/migrate/export.js), run as the Flutter app runs it: on the old
   app's origin, in a page that holds only the script, with NafasExport.postMessage as the channel.
   The old app itself saves the data first (its own store.set and photoDB.put), so the test reads
   exactly what a phone holds. Checks what is sent, that nothing is changed, that a phone without
   the old app gets an empty export (and no new database), that a photo whose file is gone is left
   out while the rest moves, and that a broken photo database gives an error. Writes
   test/fixtures/legacy_export.json for test/migration_test.dart.
   Usage: node tools/test_export.cjs            Needs Playwright (require('playwright')). */
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

const ROOT = path.join(__dirname, '..', 'app/src/main/assets/www');
const EXPORT = path.join(__dirname, '..', 'assets/migrate/export.js');
const OUT = path.join(__dirname, '..', 'test/fixtures/legacy_export.json');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.jpg': 'image/jpeg', '.png': 'image/png', '.svg': 'image/svg+xml', '.woff2': 'font/woff2' };
// The page the Flutter app loads (lib/data/migration.dart builds the same one).
const exportPage = js => `<!doctype html><html><head><meta charset="utf-8"></head><body><script>${js}</script></body></html>`;
const CHANNEL = 'window.__out = []; window.NafasExport = { postMessage: m => window.__out.push(String(m)) };';

const serve = () => new Promise(ok => {
  const srv = http.createServer((q, r) => {
    const url = decodeURIComponent(q.url.split('?')[0]);
    if (url === '/__export') {
      if (!fs.existsSync(EXPORT)) { r.writeHead(404); r.end(); return; }
      r.writeHead(200, { 'content-type': 'text/html' }); r.end(exportPage(fs.readFileSync(EXPORT, 'utf8'))); return;
    }
    const f = path.join(ROOT, url);
    if (!f.startsWith(ROOT)) { r.writeHead(403); r.end(); return; }
    fs.readFile(f, (e, b) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' }); r.end(b); });
  }).listen(0, '127.0.0.1', () => ok(srv));
});

let failed = 0, passed = 0;
const expect = (cond, what) => { if (!cond) throw new Error(what); };
async function test(name, fn) {
  try { await fn(); passed++; console.log('PASS', name); } catch (e) { failed++; console.log('FAIL', name, '—', e.message.split('\n')[0]); }
}

(async () => {
  const srv = await serve(), port = srv.address().port;
  const browser = await chromium.launch();
  const fixture = {};

  // Runs the export on an origin and gives back the messages it sent.
  async function runExport(ctx, origin) {
    const page = await ctx.newPage();
    const errors = [];
    page.on('pageerror', e => errors.push(e.message));
    const res = await page.goto(`${origin}/__export`);
    expect(res.ok(), 'no export page (assets/migrate/export.js is missing)');
    await page.waitForFunction(() => window.__out.some(m => /"t":"(done|error)"/.test(m)), null, { timeout: 10000 });
    await page.waitForTimeout(200); // nothing may come after the end
    const out = await page.evaluate(() => window.__out);
    expect(!errors.length, 'page error: ' + errors[0]);
    return { page, out, msgs: out.map(m => JSON.parse(m)) };
  }

  const ctx = await browser.newContext();
  await ctx.addInitScript(CHANNEL);
  const origin = `http://127.0.0.1:${port}`;
  let seeded;

  await test('the old app saves its data (profile, 6 events, games, celebrations, 2 photos)', async () => {
    const page = await ctx.newPage();
    await page.goto(`${origin}/index.html`);
    await page.waitForTimeout(1200);
    seeded = await page.evaluate(async () => {
      const day = Date.UTC(2026, 0, 10, 7, 30);
      store.set({
        profile: { quitAt: day, perDay: 20, perPack: 20, packPrice: 12.5, currency: 'TND', lang: 'aeb', reasons: ['صحتي', 'My kids 👧'], updatedAt: day + 5, seen: ['m20', 'd1'], goal: { name: 'Vélo', price: 300 } },
        events: [
          { id: 'e1', type: 'craving', at: day + 3600e3, trigger: 'coffee' },
          { id: 'e2', type: 'slip', at: day + 7200e3, count: 2, trigger: 'stress' },
          { id: 'e3', type: 'pledge', at: day + 86400e3 },
          { id: 'e4', type: 'move', at: day + 90000e3, kind: 'lungs' },
          { id: 'e5', type: 'restart', at: day + 100000e3 },
          { id: 'e6', type: 'craving', at: day + 110000e3 },
        ],
      });
      localStorage.setItem('nafas.games', JSON.stringify({ quiz: 8, chem: 12 }));
      localStorage.setItem('nafas.seen', JSON.stringify(['a:1', 'b:2']));
      localStorage.setItem('firebase:authUser:key:[DEFAULT]', '{"uid":"someone"}'); // not the app's own: stays behind
      const jpeg = (w, h, color) => new Promise(res => {
        const c = document.createElement('canvas'); c.width = w; c.height = h;
        const g = c.getContext('2d'); g.fillStyle = color; g.fillRect(0, 0, w, h); g.fillStyle = '#fff'; g.fillRect(4, 4, 8, 8);
        c.toBlob(res, 'image/jpeg', 0.82);
      });
      const b1 = await jpeg(64, 48, '#1846d1'), b2 = await jpeg(48, 64, '#e8433a');
      await photoDB.put({ id: 'p1', at: day + 1000, blob: b1 });
      await photoDB.put({ id: 'p2', at: day + 86400e3, blob: b2 });
      await photoDB.put({ id: 'bad', at: 'soon', blob: b1 }); // the old app never showed these two
      await photoDB.put({ id: 'noblob', at: day });
      const b64 = async b => btoa(String.fromCharCode(...new Uint8Array(await b.arrayBuffer())));
      return { v1: localStorage.getItem('nafas.v1'), photos: { p1: { at: day + 1000, b64: await b64(b1) }, p2: { at: day + 86400e3, b64: await b64(b2) } } };
    });
    await page.close();
    expect(seeded.v1 && seeded.v1.includes('"e6"'), 'the old app did not save');
  });

  await test('the export sends every nafas.* text exactly and each photo, then the end', async () => {
    const { page, out, msgs } = await runExport(ctx, origin);
    const done = msgs[msgs.length - 1], photos = msgs.filter(m => m.t === 'photo');
    expect(done.t === 'done', 'last message is ' + done.t);
    expect(msgs.slice(0, -1).every(m => m.t === 'photo'), 'only photos come before the end');
    expect(done.local['nafas.v1'] === seeded.v1, 'nafas.v1 differs');
    expect(done.local['nafas.games'] === '{"quiz":8,"chem":12}' && done.local['nafas.seen'] === '["a:1","b:2"]', 'other keys differ');
    expect(Object.keys(done.local).every(k => k.startsWith('nafas.')), 'a key that is not the app\'s was sent');
    expect(done.photos === 2 && photos.length === 2, `photos: ${photos.length}, said ${done.photos}`);
    for (const p of photos) {
      const want = seeded.photos[p.id];
      expect(want && p.at === want.at && p.b64 === want.b64 && p.type === 'image/jpeg', 'photo ' + p.id + ' differs');
    }
    const after = await page.evaluate(() => new Promise(res => {
      const r = indexedDB.open('nafas-photos');
      r.onsuccess = () => { const q = r.result.transaction('photos').objectStore('photos').count(); q.onsuccess = () => res({ n: q.result, v1: localStorage.getItem('nafas.v1') }); };
    }));
    expect(after.n === 4 && after.v1 === seeded.v1, 'the export changed the old data');
    fixture.messages = out;
    fixture.expect = seeded;
    await page.close();
  });

  await test('a phone without the old app: an empty export and no new database', async () => {
    const fresh = await browser.newContext();
    await fresh.addInitScript(CHANNEL);
    const { page, out, msgs } = await runExport(fresh, `http://localhost:${port}`);
    expect(msgs.length === 1 && msgs[0].t === 'done' && msgs[0].photos === 0 && !Object.keys(msgs[0].local).length, 'not empty: ' + out[0]);
    const dbs = await page.evaluate(() => indexedDB.databases());
    expect(!dbs.some(d => d.name === 'nafas-photos'), 'the export created the photo database');
    fixture.fresh = out;
    await fresh.close();
  });

  await test('a photo whose file is gone (the old app was stopped while saving it) is left out; the rest moves', async () => {
    const dir = fs.mkdtempSync(path.join(require('os').tmpdir(), 'nafas-export-'));
    try {
      let pctx = await chromium.launchPersistentContext(dir);
      let page = await pctx.newPage();
      await page.goto(`${origin}/index.html`);
      await page.waitForTimeout(1200);
      const v1 = await page.evaluate(async () => {
        store.set({ profile: null, events: [{ id: 'e1', type: 'craving', at: Date.UTC(2026, 0, 10) }] });
        const blob = n => new Blob([new Uint8Array(n).fill(7)], { type: 'image/jpeg' });
        await photoDB.put({ id: 'p1', at: 1, blob: blob(1111) });
        await photoDB.put({ id: 'p2', at: 2, blob: blob(2222) });
        await photoDB.put({ id: 'p3', at: 3, blob: blob(3333) });
        return localStorage.getItem('nafas.v1');
      });
      await pctx.close();
      const files = [];
      const walk = d => {
        for (const e of fs.readdirSync(d, { withFileTypes: true })) {
          const f = path.join(d, e.name);
          if (e.isDirectory()) walk(f); else files.push(f);
        }
      };
      walk(path.join(dir, 'Default', 'IndexedDB'));
      const gone = files.filter(f => /\.indexeddb\.blob/.test(f) && fs.statSync(f).size === 2222);
      expect(gone.length === 1, 'no file for the second photo among ' + files.length);
      fs.unlinkSync(gone[0]);
      pctx = await chromium.launchPersistentContext(dir);
      await pctx.addInitScript(CHANNEL);
      const { msgs } = await runExport(pctx, origin);
      const done = msgs[msgs.length - 1], photos = msgs.filter(m => m.t === 'photo');
      expect(done.t === 'done', 'ended with ' + JSON.stringify(done).slice(0, 200));
      expect(done.local['nafas.v1'] === v1, 'nafas.v1 differs');
      expect(done.photos === 2 && photos.map(p => p.id).join() === 'p1,p3', 'photos: ' + photos.map(p => p.id));
      expect(photos.every(p => Buffer.from(p.b64, 'base64').length === (p.id === 'p1' ? 1111 : 3333)), 'photo bytes differ');
      await pctx.close();
    } finally {
      fs.rmSync(dir, { recursive: true, force: true });
    }
  });

  await test('a photo database that cannot be read gives an error, not an empty export', async () => {
    const broken = await browser.newContext();
    await broken.addInitScript(CHANNEL + `IDBFactory.prototype.open = function () { throw new Error('broken'); };
      IDBFactory.prototype.databases = async () => [{ name: 'nafas-photos', version: 1 }];`);
    const { msgs } = await runExport(broken, `http://localhost:${port}`);
    expect(msgs.length === 1 && msgs[0].t === 'error', 'got ' + JSON.stringify(msgs[0]));
    fixture.error = msgs.map(m => JSON.stringify(m));
    await broken.close();
  });

  await browser.close(); srv.close();
  if (!failed) fs.writeFileSync(OUT, JSON.stringify(fixture, null, 1) + '\n');
  console.log(`\n${passed} passed, ${failed} failed` + (failed ? '' : ` — wrote ${path.relative(process.cwd(), OUT)}`));
  process.exit(failed ? 1 : 0);
})();
