/* Layout audit, as on an Android phone with edge-to-edge system bars.
   Opens the intro, the onboarding steps, every page and the full-screen views (SOS, workout, games,
   story, post, chat, dialogs) in each language, with a fake NafasAndroid that reports a 28px status bar
   and a 48px navigation bar (what MainActivity sends), and with tools/mock.js standing in for the
   community backend. On each screen it looks for:
     - squeezed text (letter-spacing below -7% of the font size, e.g. a class leaking from elsewhere),
     - text wider than its box, or running off the screen,
     - a page wider than the screen,
     - buttons or links of a fixed bar sitting under the status bar or the navigation bar,
     - broken pictures, requests that fail, console errors,
     - a page that opens scrolled down, an element id equal to a page name (the browser jumps to it),
     - a page where no bottom tab is lit.
   Usage: node tools/audit_layout.cjs [langs] [width]   e.g.  node tools/audit_layout.cjs en,de 360
          STRESS=1 node tools/audit_layout.cjs ...   big numbers: 420 days, 30 a day, a pack at 35,000 IDR
          DARK=1 node tools/audit_layout.cjs ...     the phone in dark mode
   Needs Playwright (require('playwright')). Screenshots go to tools/shots/audit/. */
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

const ROOT = path.join(__dirname, '..', 'app/src/main/assets/www');
const LANGS = (process.argv[2] || 'en,fr,aeb,aeb-latn,ar,es,de,it,pt,tr').split(',');
const WIDTH = +(process.argv[3] || 384), HEIGHT = Math.round(WIDTH * 2.1667);
const SAT = 28, SAB = 48, STRESS = !!process.env.STRESS, DARK = !!process.env.DARK;
let PORT = 0; // any free port, so several runs can go side by side
const SHOTS = path.join(__dirname, 'shots', 'audit');
const PAGES = ['home', 'money', 'health', 'symptoms', 'progress', 'badges', 'triggers', 'photos', 'journal', 'move', 'games',
  'community', 'explore', 'create', 'activity', 'inbox', 'me', 'prefs', 'reasons', 'doctors', 'mod'];
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.jpg': 'image/jpeg', '.png': 'image/png', '.svg': 'image/svg+xml', '.json': 'application/json' };

// Runs in the page: the checks for the screen as it is now.
function check({ sat, sab }) {
  const W = innerWidth, H = innerHeight, out = [];
  const desc = el => {
    const t = (el.innerText || el.value || el.getAttribute('aria-label') || '').trim().replace(/\s+/g, ' ').slice(0, 40);
    return `<${el.tagName.toLowerCase()}${el.id ? '#' + el.id : ''}${el.classList.length ? '.' + [...el.classList].join('.') : ''}> "${t}"`;
  };
  const shown = el => {
    const r = el.getBoundingClientRect();
    if (!r.width || !r.height) return null;
    for (let e = el; e; e = e.parentElement) {
      const cs = getComputedStyle(e);
      if (cs.visibility === 'hidden' || cs.display === 'none' || +cs.opacity === 0) return null;
    }
    return r;
  };
  const scrollerX = el => { for (let e = el.parentElement; e; e = e.parentElement) if (/(auto|scroll|hidden|clip)/.test(getComputedStyle(e).overflowX) && e !== document.body && e !== document.documentElement) return e; return null; };
  const fixedUp = el => { for (let e = el; e; e = e.parentElement) { const p = getComputedStyle(e).position; if (p === 'fixed' || p === 'sticky') return e; } return el.closest('dialog[open]'); };
  if (document.documentElement.scrollWidth > W + 1) out.push(`page wider than the screen (${document.documentElement.scrollWidth}px > ${W}px)`);
  for (const el of document.querySelectorAll('body *')) {
    if (!/[^\s]/.test([...el.childNodes].filter(n => n.nodeType === 3).map(n => n.textContent).join(''))) continue;
    const r = shown(el);
    if (!r) continue;
    const cs = getComputedStyle(el), fs = parseFloat(cs.fontSize);
    const ls = cs.letterSpacing === 'normal' ? 0 : parseFloat(cs.letterSpacing);
    if (ls / fs < -0.07) out.push(`squeezed text (letter-spacing ${ls.toFixed(1)}px on ${fs}px): ${desc(el)}`);
    if (cs.display !== 'inline' && el.scrollWidth > el.clientWidth + 2 && !/(auto|scroll)/.test(cs.overflowX)) {
      if (cs.webkitLineClamp && cs.webkitLineClamp !== 'none') {
        // a preview cut after a few lines on purpose (post tiles)
      } else if (cs.textOverflow === 'ellipsis' || /(hidden|clip)/.test(cs.overflowX)) {
        // names may end in "…"; numbers (a digit standing alone, not a letter as in Derja "3a9li") and labels
        // marked .fit may not
        if (/(^|[^\p{L}\d])\d+([^\p{L}]|$)/u.test(el.textContent) || el.classList.contains('fit')) out.push(`text cut off (${el.scrollWidth}px in ${el.clientWidth}px): ${desc(el)}`);
      } else {
        // text spilling out of its box is fine over empty space (e.g. a month name over the calendar),
        // not when it runs into a neighbour with text or out of its parent
        const range = document.createRange(); range.selectNodeContents(el);
        const tr = range.getBoundingClientRect(), pr = el.parentElement.getBoundingClientRect();
        const hit = [el.previousElementSibling, el.nextElementSibling].filter(n => n && n.textContent.trim()).map(n => n.getBoundingClientRect())
          .some(q => tr.left < q.right - 1 && tr.right > q.left + 1 && tr.top < q.bottom - 1 && tr.bottom > q.top + 1);
        if (hit || tr.right > pr.right + 1 || tr.left < pr.left - 1) out.push(`text runs out of its box (${el.scrollWidth}px > ${el.clientWidth}px): ${desc(el)}`);
      }
    }
    const sc = scrollerX(el);
    if (!sc && (r.right > W + 1 || r.left < -1)) out.push(`text off the screen (${Math.round(r.left)}..${Math.round(r.right)}): ${desc(el)}`);
  }
  for (const el of document.querySelectorAll('a[href],button,input,select,textarea,[role=button],label.filel')) {
    const r = shown(el);
    if (!r || r.bottom <= 0 || r.top >= H) continue;
    const fx = fixedUp(el);
    if (!fx) continue;
    // in a full-screen view that scrolls, a control lower down is reached by scrolling: only what can't be
    // scrolled clear of the bar counts (sticky controls stay where they are, so they always count)
    let sticky = false;
    for (let e = el; e && e !== fx; e = e.parentElement) if (getComputedStyle(e).position === 'sticky') sticky = true;
    let sc = null;
    for (let e = el.parentElement; e; e = e.parentElement) { const o = getComputedStyle(e).overflowY; if (/(auto|scroll)/.test(o) && e.scrollHeight > e.clientHeight + 1) { sc = e; break; } }
    const room = sc && !sticky ? sc.scrollHeight - sc.clientHeight - sc.scrollTop : 0;
    if (r.top < sat - 0.5) out.push(`control under the status bar (top ${Math.round(r.top)}px): ${desc(el)}`);
    if (r.bottom - room > H - sab + 0.5) out.push(`control under the navigation bar (bottom ${Math.round(r.bottom)}px of ${H}): ${desc(el)}`);
  }
  for (const im of document.images) if (im.complete && im.currentSrc && !im.naturalWidth && shown(im)) out.push(`broken picture: ${im.currentSrc.slice(0, 80)}`);
  return out;
}

const serve = () => new Promise(ok => {
  const srv = http.createServer((q, r) => {
    const f = path.join(ROOT, decodeURIComponent(q.url.split('?')[0]));
    if (!f.startsWith(ROOT)) { r.writeHead(403); r.end(); return; }
    fs.readFile(f, (e, b) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' }); r.end(b); });
  }).listen(0, '127.0.0.1', () => { PORT = srv.address().port; ok(srv); });
});

(async () => {
  fs.mkdirSync(SHOTS, { recursive: true });
  const srv = await serve();
  const browser = await chromium.launch();
  const mock = fs.readFileSync(path.join(__dirname, 'mock.js'), 'utf8');
  const bars = `window.NafasAndroid = { insets: () => '{"t":${SAT},"r":0,"b":${SAB},"l":0}' };`;
  let total = 0;
  for (const lang of LANGS) {
    const found = new Map();
    const note = (screen, list) => list.forEach(x => { if (!found.has(x)) found.set(x, screen); });
    const open = async withMock => {
      const ctx = await browser.newContext({ viewport: { width: WIDTH, height: HEIGHT }, deviceScaleFactor: 1, reducedMotion: 'reduce', colorScheme: DARK ? 'dark' : 'light', hasTouch: true, isMobile: true });
      await ctx.route(u => !u.href.startsWith(`http://127.0.0.1:${PORT}/`), r => r.abort());
      await ctx.addInitScript(bars + (withMock ? `window.__lang = '${lang}';\n${mock}` : `try { localStorage.setItem('nafas.lang', '${lang}'); } catch (e) {}`));
      if (withMock && STRESS) await ctx.addInitScript(() => {
        const s = JSON.parse(localStorage.getItem('nafas.v1'));
        Object.assign(s.profile, { quitAt: Date.now() - 420 * 864e5, perDay: 30, perPack: 20, packPrice: 35000, currency: 'IDR', goal: { name: 'Motorbike', price: 25000000 } });
        localStorage.setItem('nafas.v1', JSON.stringify(s));
      });
      const page = await ctx.newPage();
      page.on('pageerror', e => note('(script)', [`script error: ${e.message}`]));
      page.on('console', m => { if (m.type() === 'error' && !/navigator\.vibrate|ERR_FAILED/.test(m.text())) note('(console)', [`console error: ${m.text().slice(0, 140)}`]); });
      page.on('response', r => { if (r.status() >= 400 && !/favicon/.test(r.url())) note('(network)', [`${r.status()} ${r.url().replace(/^http:\/\/[^/]+/, '')}`]); });
      return { ctx, page };
    };
    const look = async (page, screen) => {
      await page.waitForTimeout(350);
      note(screen, await page.evaluate(check, { sat: SAT, sab: SAB }));
      await page.screenshot({ path: path.join(SHOTS, `${lang}-${WIDTH}${STRESS ? '-stress' : ''}${DARK ? '-dark' : ''}-${screen}.png`) });
    };

    // first start: intro slides and the onboarding steps
    {
      const { ctx, page } = await open(false);
      await page.goto(`http://127.0.0.1:${PORT}/index.html`);
      await page.waitForTimeout(600);
      await page.evaluate(l => { if (typeof setLang === 'function') setLang(l); else { lang = l; applyLang(); } }, lang).catch(() => {});
      const n = await page.evaluate(() => document.querySelectorAll('#slides > .slide').length);
      for (let i = 0; i < n; i++) { await page.evaluate(i => goSlide(i, true), i); await look(page, `intro${i + 1}`); }
      await page.evaluate(() => startOb());
      for (let s = 0; s < 4; s++) { await page.evaluate(s => { ob.step = s; renderOb(); }, s); await look(page, `onboarding${s + 1}`); }
      await ctx.close();
    }
    // the app, with the community stand-in
    {
      const { ctx, page } = await open(true);
      await page.goto(`http://127.0.0.1:${PORT}/index.html#home`);
      await page.waitForTimeout(1500);
      await page.evaluate(() => { const b = document.querySelector('#partyGo'); if (b && !document.querySelector('#party').hidden) b.click(); state.profile.seen = C.unlocked(stats()); });
      // an element whose id is a page name makes the browser jump to it when that page opens
      note('(page ids)', await page.evaluate(() => Object.keys(PAGES).filter(k => document.getElementById(k)).map(k => `element id "${k}" is also a page name`)));
      for (const v of PAGES) {
        await page.evaluate(v => { location.hash = v; }, v);
        await page.waitForTimeout(250);
        await look(page, v);
        const y = await page.evaluate(() => Math.round(scrollY));
        if (y > 0) note(v, [`opens scrolled down ${y}px (a new page starts at the top)`]);
        const lit = await page.evaluate(() => !!document.querySelector('.top nav a[aria-current="page"]'));
        if (!lit) note(v, [`no bottom tab is lit (${v})`]);
        // also the bottom of long pages
        const long = await page.evaluate(() => document.documentElement.scrollHeight > innerHeight * 1.3);
        if (long) { await page.evaluate(() => scrollTo(0, document.documentElement.scrollHeight)); await look(page, v + '-end'); await page.evaluate(() => scrollTo(0, 0)); }
      }
      const views = [
        ['user', () => openView('user', 'u2')],
        ['post', () => openView('post', 'u2:p1')],
        ['chat', () => openView('chat', 'u2')],
        ['story', () => openStory('u2')],
        ['sos', () => { closeStory(); location.hash = 'home'; openSos(); }],
        ['workout', () => { closeSos(); openWork(Object.keys(R_IC)[0]); }],
        ['game-crush', () => { closeWork(); openGame('crush'); }],
        ['game-chem', () => { closeGame(); openGame('chem'); }],
        ['game-tf', () => { closeGame(); openGame('tf'); }],
        ['party', () => { closeGame(); openParty(t('cel.title'), '3', 'x', '', ''); }],
        ['dlg-lang', () => { closeParty(); document.querySelector('#langDlg').showModal(); }],
        ['dlg-currency', () => { document.querySelector('#langDlg').close(); document.querySelector('#curDlg').showModal(); }],
        ['dlg-edit', () => { document.querySelector('#curDlg').close(); location.hash = 'user'; openView('user', com.me); setTimeout(() => { const b = document.querySelector('#uEdit'); if (b) b.click(); else console.error('audit: no #uEdit button'); }, 300); }],
      ];
      for (const [name, fn] of views) {
        try { await page.evaluate(fn); } catch (e) { note(name, [`could not open: ${e.message.split('\n')[0]}`]); continue; }
        await page.waitForTimeout(name === 'dlg-edit' ? 700 : 300);
        await look(page, name);
      }
      await ctx.close();
    }
    total += found.size;
    console.log(`\n== ${lang} (${WIDTH}px): ${found.size ? found.size + ' problem(s)' : 'no problems'}`);
    for (const [x, screen] of found) console.log(`  [${screen}] ${x}`);
  }
  await browser.close();
  srv.close();
  process.exitCode = total ? 1 : 0;
})();
