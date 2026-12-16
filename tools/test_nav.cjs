/* Navigation and feel test: what the phone's Back button, the tabs and the back arrow do, whether the
   app keeps your place, and how it answers a touch and the keyboard. Back is what MainActivity calls:
   window.nafasBack(), which answers 'done' (it handled it) or 'exit' (leave the app). Runs the app in
   headless Chrome with tools/mock.js as the community backend and fake Android bars.
   Usage: node tools/test_nav.cjs            Needs Playwright (require('playwright')). */
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

const ROOT = path.join(__dirname, '..', 'app/src/main/assets/www');
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.jpg': 'image/jpeg', '.png': 'image/png', '.svg': 'image/svg+xml', '.woff2': 'font/woff2' };
const BARS = `window.__icons = []; window.NafasAndroid = { insets: () => '{"t":28,"r":0,"b":48,"l":0}', navIcons: t => window.__icons.push(t) };`;
const MOCK = fs.readFileSync(path.join(__dirname, 'mock.js'), 'utf8');

const serve = () => new Promise(ok => {
  const srv = http.createServer((q, r) => {
    const f = path.join(ROOT, decodeURIComponent(q.url.split('?')[0]));
    if (!f.startsWith(ROOT)) { r.writeHead(403); r.end(); return; }
    fs.readFile(f, (e, b) => { if (e) { r.writeHead(404); r.end(); return; } r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' }); r.end(b); });
  }).listen(0, '127.0.0.1', () => ok(srv));
});

let failed = 0, passed = 0;
const near = (a, b) => Math.abs(a - b) <= 3;

(async () => {
  const srv = await serve(), base = `http://127.0.0.1:${srv.address().port}/index.html`;
  const browser = await chromium.launch();
  const errors = [];

  // A fresh phone: the app with a profile and the community stand-in (withProfile), or a first start.
  async function open(hash, withProfile = true, motion = 'reduce', scheme = 'light') {
    const ctx = await browser.newContext({ viewport: { width: 384, height: 832 }, hasTouch: true, isMobile: true, reducedMotion: motion, colorScheme: scheme });
    const here = base.replace('/index.html', '/'), away = [];
    ctx.on('request', q => { if (!q.url().startsWith(here) && !/^(data|blob):/.test(q.url())) away.push(q.url()); });
    await ctx.route(u => !u.href.startsWith(here), r => r.abort());
    await ctx.addInitScript(BARS + (withProfile ? `window.__lang = 'en';\n${MOCK}` : ''));
    const page = await ctx.newPage();
    page.on('pageerror', e => errors.push(e.message));
    await page.goto(base + (hash ? '#' + hash : ''));
    await page.waitForTimeout(1200);
    if (withProfile) await page.evaluate(() => { if (!$('#party').hidden) closeParty(); state.profile.seen = C.unlocked(stats()); });
    return { ctx, page, away };
  }
  const st = page => page.evaluate(() => ({ hash: location.hash, y: Math.round(scrollY) }));
  const back = async page => { const r = await page.evaluate(() => window.nafasBack()); await page.waitForTimeout(350); return r; };
  const go = async (page, h) => { await page.evaluate(h => { location.hash = h; }, h); await page.waitForTimeout(350); };
  const scroll = async (page, y) => { await page.evaluate(y => scrollTo(0, y), y); await page.waitForTimeout(150); return (await st(page)).y; };
  const tab = async (page, t) => { await page.click(`.top nav a[data-tab="${t}"]`); await page.waitForTimeout(350); };

  async function test(name, fn) {
    errors.length = 0;
    try {
      await fn();
      if (errors.length) throw new Error('page error: ' + errors[0]);
      passed++; console.log('PASS', name);
    } catch (e) { failed++; console.log('FAIL', name, '—', e.message.split('\n')[0]); }
  }
  const expect = (cond, what) => { if (!cond) throw new Error(what); };

  await test('Back closes the craving screen and stays on Today', async () => {
    const { ctx, page } = await open('home');
    await page.click('#sosBtn'); await page.waitForTimeout(200);
    expect(await back(page) === 'done', 'nafasBack did not answer done');
    expect(await page.evaluate(() => $('#sos').hidden), 'SOS still open');
    expect((await st(page)).hash === '#home', 'left Today');
    expect(await back(page) === 'exit', 'second Back on Today should leave the app');
    await ctx.close();
  });

  await test('Back closes an open window (dialog) without changing page', async () => {
    const { ctx, page } = await open('me');
    await page.evaluate(() => $('#langDlg').showModal());
    expect(await back(page) === 'done', 'not done');
    expect(await page.evaluate(() => !document.querySelector('dialog[open]')), 'dialog still open');
    expect((await st(page)).hash === '#me', 'page changed');
    await ctx.close();
  });

  await test('Back closes the celebration, the story, the workout and the game', async () => {
    const { ctx, page } = await open('home');
    await page.evaluate(() => openParty('x', '1', '', '', '')); expect(await back(page) === 'done', 'party: not done');
    expect(await page.evaluate(() => $('#party').hidden), 'party still open');
    await go(page, 'community'); await page.evaluate(() => openStory('u2')); await page.waitForTimeout(150);
    expect(await back(page) === 'done', 'story: not done'); expect(await page.evaluate(() => $('#story').hidden), 'story still open');
    await go(page, 'move'); await page.evaluate(() => openWork(Object.keys(R_IC)[0]));
    expect(await back(page) === 'done', 'workout: not done'); expect(await page.evaluate(() => $('#work').hidden), 'workout still open');
    await page.evaluate(() => openGame('tf'));
    expect(await back(page) === 'done', 'game: not done'); expect(await page.evaluate(() => $('#game').hidden), 'game still open');
    expect((await st(page)).hash === '#move', 'page changed while closing layers');
    await ctx.close();
  });

  await test('Back closes a post menu before leaving the feed', async () => {
    const { ctx, page } = await open('community');
    await page.click('[data-view="community"] [data-menu]'); await page.waitForTimeout(150);
    expect(await page.evaluate(() => !!document.querySelector('.pMenu')), 'menu did not open');
    expect(await back(page) === 'done', 'not done');
    expect(await page.evaluate(() => !document.querySelector('.pMenu')), 'menu still open');
    expect((await st(page)).hash === '#community', 'left the feed');
    await ctx.close();
  });

  await test('Tabs do not pile up: Back from any tab goes to Today, then leaves', async () => {
    const { ctx, page } = await open('home');
    for (const t of ['health', 'community', 'move', 'me']) await tab(page, t);
    expect(await back(page) === 'done', 'not done');
    expect((await st(page)).hash === '#home', 'Back from Me did not go to Today: ' + (await st(page)).hash);
    expect(await back(page) === 'exit', 'Back on Today should leave');
    await ctx.close();
  });

  await test('Community bar pages go back to the feed, then Today', async () => {
    const { ctx, page } = await open('community');
    await page.click('#cmBar [data-cm="explore"]'); await page.waitForTimeout(350);
    expect(await back(page) === 'done', 'not done');
    expect((await st(page)).hash === '#community', 'Explore → ' + (await st(page)).hash);
    expect(await back(page) === 'done' && (await st(page)).hash === '#home', 'feed should go back to Today');
    await ctx.close();
  });

  await test('A sub-page goes back to where you came from, at the same place', async () => {
    const { ctx, page } = await open('me');
    const y = await scroll(page, 300);
    await page.click('[data-view="me"] a[href="#badges"]'); await page.waitForTimeout(350);
    expect((await st(page)).hash === '#badges' && (await st(page)).y === 0, 'Badges did not open at the top');
    expect(await back(page) === 'done', 'not done');
    const s = await st(page);
    expect(s.hash === '#me' && near(s.y, y), `expected #me at ${y}, got ${s.hash} at ${s.y}`);
    await ctx.close();
  });

  await test('The back arrow goes back to where you came from', async () => {
    const { ctx, page } = await open('home');
    await page.click('#tBadges'); await page.waitForTimeout(350);
    expect((await st(page)).hash === '#badges', 'tile did not open Badges');
    await page.click('#subBack'); await page.waitForTimeout(350);
    expect((await st(page)).hash === '#home', 'arrow went to ' + (await st(page)).hash);
    await ctx.close();
  });

  await test('The feed keeps your place after opening a profile', async () => {
    const { ctx, page } = await open('community');
    const y = await scroll(page, 1400);
    await page.evaluate(() => [...document.querySelectorAll('[data-view="community"] [data-ouser]')].find(x => x.getBoundingClientRect().top > 80).click());
    await page.waitForTimeout(350);
    expect((await st(page)).hash === '#user', 'profile did not open');
    expect((await st(page)).y === 0, 'profile did not open at the top');
    expect(await back(page) === 'done', 'not done');
    const s = await st(page);
    expect(s.hash === '#community' && near(s.y, y), `expected feed at ${y}, got ${s.hash} at ${s.y}`);
    await ctx.close();
  });

  await test('Profile to profile: Back returns to the first profile', async () => {
    const { ctx, page } = await open('community');
    await page.evaluate(() => openView('user', 'u2')); await page.waitForTimeout(300);
    await page.evaluate(() => openView('user', 'u3')); await page.waitForTimeout(300);
    expect(await back(page) === 'done', 'not done');
    const v = await page.evaluate(() => [location.hash, com.view.user]);
    expect(v[0] === '#user' && v[1] === 'u2', 'got ' + v.join(' '));
    expect(await back(page) === 'done' && (await st(page)).hash === '#community', 'then the feed');
    await ctx.close();
  });

  await test('Each tab keeps its place when you switch tabs', async () => {
    const { ctx, page } = await open('home');
    const y = await scroll(page, 500);
    await tab(page, 'health'); await tab(page, 'home');
    expect(near((await st(page)).y, y), `Today at ${(await st(page)).y}, expected ${y}`);
    await ctx.close();
  });

  await test('Tapping the tab you are on scrolls to the top', async () => {
    const { ctx, page } = await open('home');
    await scroll(page, 500);
    await tab(page, 'home');
    expect((await st(page)).y === 0 && (await st(page)).hash === '#home', 'still at ' + (await st(page)).y);
    await ctx.close();
  });

  await test('Badges, Journal and Games open at the top', async () => {
    const { ctx, page } = await open('me');
    for (const v of ['badges', 'journal', 'games']) {
      await go(page, 'me'); await scroll(page, 400);
      await go(page, v);
      expect((await st(page)).y === 0, `${v} opened at ${(await st(page)).y}`);
    }
    await ctx.close();
  });

  await test('Opened straight on a sub-page: Back walks up to Today, then leaves', async () => {
    const { ctx, page } = await open('badges');
    expect(await back(page) === 'done' && (await st(page)).hash === '#me', 'not Me: ' + (await st(page)).hash);
    expect(await back(page) === 'done' && (await st(page)).hash === '#home', 'not Today');
    expect(await back(page) === 'exit', 'should leave');
    await ctx.close();
  });

  await test('A post that disappears on the way back does not break Back', async () => {
    const { ctx, page } = await open('community');
    await page.evaluate(() => openView('post', 'u2:p1')); await page.waitForTimeout(300);
    await page.evaluate(() => openView('user', 'u3')); await page.waitForTimeout(300);
    await page.evaluate(() => { const d = JSON.parse(JSON.stringify(window.__store['feed/u2'])); d.posts = []; return com.db.doc('feed/u2').set(d); });
    await page.waitForTimeout(300);
    expect(await back(page) === 'done', 'not done');
    const h = (await st(page)).hash.slice(1);
    expect(await page.evaluate(h => !!PAGES[h], h), 'landed on an unknown page: ' + h);
    expect(await back(page) === 'done', 'second Back not done');
    await ctx.close();
  });

  await test('Intro: Back goes to the previous slide, and leaves from the first', async () => {
    const { ctx, page } = await open('', false);
    await page.evaluate(() => goSlide(2, true));
    expect(await back(page) === 'done' && await page.evaluate(() => slideI) === 1, 'not slide 2');
    await page.evaluate(() => goSlide(0, true));
    expect(await back(page) === 'exit', 'first slide should leave');
    await ctx.close();
  });

  await test('Onboarding: Back goes to the previous step, then to the intro', async () => {
    const { ctx, page } = await open('', false);
    await page.evaluate(() => { startOb(); ob.step = 2; renderOb(); });
    expect(await back(page) === 'done' && await page.evaluate(() => ob.step) === 1, 'not step 2');
    await page.evaluate(() => { ob.step = 0; renderOb(); });
    expect(await back(page) === 'done' && await page.evaluate(() => !$('#intro').hidden && $('#ob').hidden), 'not back on the intro');
    expect(await page.evaluate(() => $('#app').hidden), 'the app showed without a profile');
    await ctx.close();
  });

  await test('Escape closes the craving screen', async () => {
    const { ctx, page } = await open('home');
    await page.click('#sosBtn'); await page.waitForTimeout(150);
    await page.keyboard.press('Escape'); await page.waitForTimeout(150);
    expect(await page.evaluate(() => $('#sos').hidden), 'SOS still open');
    await ctx.close();
  });

  // the computed scale of an element while it is pressed (CSS :active forced through DevTools)
  async function pressedScale(page, sel, inner) {
    const cdp = await page.context().newCDPSession(page);
    await cdp.send('DOM.enable'); await cdp.send('CSS.enable');
    const { root } = await cdp.send('DOM.getDocument');
    const { nodeId } = await cdp.send('DOM.querySelector', { nodeId: root.nodeId, selector: sel });
    if (!nodeId) throw new Error('no element ' + sel);
    await cdp.send('CSS.forcePseudoState', { nodeId, forcedPseudoClasses: ['active'] });
    const v = await page.evaluate(([sel, inner]) => { const el = document.querySelector(sel); return getComputedStyle(inner ? el.querySelector(inner) : el).scale; }, [sel, inner]);
    await cdp.send('CSS.forcePseudoState', { nodeId, forcedPseudoClasses: [] });
    await cdp.detach();
    return v;
  }

  await test('Buttons, tiles and tabs show they are pressed', async () => {
    const { ctx, page } = await open('home');
    expect(await pressedScale(page, '#pledgeBtn') === '0.96', 'button: ' + await pressedScale(page, '#pledgeBtn'));
    expect(await pressedScale(page, '#sosBtn') === '0.985', 'wide button: ' + await pressedScale(page, '#sosBtn'));
    expect(await pressedScale(page, '.tile') === '0.985', 'tile: ' + await pressedScale(page, '.tile'));
    expect(await pressedScale(page, '.top nav a[data-tab="health"]') === 'none', 'a tab cell should not shrink');
    expect(await pressedScale(page, '.top nav a[data-tab="health"]', '.ic') === '0.88', 'tab icon: ' + await pressedScale(page, '.top nav a[data-tab="health"]', '.ic'));
    expect(await page.evaluate(() => getComputedStyle($('.tile')).scale) === 'none', 'a tile is shrunk without a touch');
    await ctx.close();
  });

  await test('A long press does not select the text of buttons and tiles, but does in messages and fields', async () => {
    const { ctx, page } = await open('home');
    const us = sel => page.evaluate(sel => { const c = getComputedStyle(document.querySelector(sel)); return c.userSelect || c.webkitUserSelect; }, sel);
    expect(await us('.tile') === 'none', 'tile: ' + await us('.tile'));
    expect(await us('.top nav a') === 'none', 'tab: ' + await us('.top nav a'));
    await page.evaluate(() => openView('chat', 'u2')); await page.waitForTimeout(300);
    expect(await us('#chIn') !== 'none', 'message field: ' + await us('#chIn'));
    expect(await us('.msgs') === 'text', 'messages: ' + await us('.msgs'));
    await ctx.close();
  });

  await test('The tab bar steps aside while typing, and comes back', async () => {
    const { ctx, page } = await open('home');
    const navShown = () => page.evaluate(() => getComputedStyle($('.top nav')).display !== 'none');
    expect(await navShown(), 'tab bar hidden before typing');
    await page.evaluate(() => nafasInsets({ t: 28, r: 0, b: 0, l: 0, k: 300 }));
    expect(!(await navShown()), 'tab bar still shown with the keyboard open');
    await page.evaluate(() => openView('chat', 'u2')); await page.waitForTimeout(300);
    expect(await page.evaluate(() => getComputedStyle($('#chForm')).bottom) === '0px', 'message box not on the keyboard: ' + await page.evaluate(() => getComputedStyle($('#chForm')).bottom));
    await page.evaluate(() => nafasInsets({ t: 28, r: 0, b: 48, l: 0, k: 0 }));
    expect(await navShown(), 'tab bar did not come back');
    await ctx.close();
  });

  await test('A new page fades in, unless the phone asks for less motion', async () => {
    for (const [motion, want] of [['no-preference', 'pageIn'], ['reduce', 'none']]) {
      const { ctx, page } = await open('home', true, motion);
      await tab(page, 'health');
      const a = await page.evaluate(() => getComputedStyle(document.querySelector('[data-view="health"]')).animationName);
      expect(a === want, `${motion}: animation ${a}, expected ${want}`);
      await ctx.close();
    }
  });

  await test('The fonts come with the app: nothing is fetched from the internet', async () => {
    const { ctx, page, away } = await open('home');
    await tab(page, 'community'); await tab(page, 'me');
    const missing = await page.evaluate(async () => {
      const want = [['700 20px Sora', '12'], ['400 16px Figtree', 'Aa'], ['600 16px "IBM Plex Sans Arabic"', 'سلام'], ['700 20px "Noto Kufi Arabic"', 'سلام']];
      const out = [];
      for (const [f, s] of want) if (!(await document.fonts.load(f, s)).length) out.push(f);
      return out;
    });
    expect(!away.length, 'fetched from the internet: ' + away[0]);
    expect(!missing.length, 'font not in the app: ' + missing.join(', '));
    await ctx.close();
  });

  await test('Numbers are fitted again when a font finishes loading', async () => {
    const { ctx, page } = await open('home');
    const calls = await page.evaluate(async () => {
      let n = 0; const real = fitText;
      window.fitText = () => { n++; real(); };
      await document.fonts.load('700 20px "Noto Kufi Arabic"', 'سلام');
      await new Promise(r => setTimeout(r, 100));
      window.fitText = real;
      return n;
    });
    expect(calls > 0, 'text was not fitted again after a font loaded');
    await ctx.close();
  });

  await test('The phone\'s navigation buttons stay readable: dark on a light page, light on dark screens', async () => {
    const icons = page => page.evaluate(() => window.__icons[window.__icons.length - 1]);
    const tick = page => page.waitForTimeout(100);
    let { ctx, page } = await open('home');
    expect(await icons(page) === 'dark', 'light page: ' + await icons(page));
    await page.click('#sosBtn'); await tick(page);
    expect(await icons(page) === 'light', 'craving screen: ' + await icons(page));
    await back(page); expect(await icons(page) === 'dark', 'after the craving screen: ' + await icons(page));
    await page.evaluate(() => $('#langDlg').showModal()); await tick(page);
    expect(await icons(page) === 'light', 'open window: ' + await icons(page));
    await back(page); expect(await icons(page) === 'dark', 'after the window: ' + await icons(page));
    await page.evaluate(() => openGame('tf')); await tick(page);
    expect(await icons(page) === 'light', 'game: ' + await icons(page));
    await ctx.close();
    ({ ctx, page } = await open('', false));
    expect(await icons(page) === 'light', 'intro: ' + await icons(page));
    await page.evaluate(() => startOb()); await tick(page);
    expect(await icons(page) === 'dark', 'onboarding: ' + await icons(page));
    await ctx.close();
    ({ ctx, page } = await open('home', true, 'reduce', 'dark'));
    expect(await icons(page) === 'light', 'dark mode: ' + await icons(page));
    await ctx.close();
  });

  await browser.close();
  srv.close();
  console.log(`\n${passed} passed, ${failed} failed`);
  process.exitCode = failed ? 1 : 0;
})();
