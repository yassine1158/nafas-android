// The website's builder: every page in the ten languages, every string escaped, the right direction for
// right-to-left languages, the privacy policy's sections as in the app, the delete page's strings, the way to
// Google Play (never a free APK), and the store kit only when asked. Run: cd tools/site && npm test
'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { build, readSite, esc } = require('../build.cjs');
const { pick } = require('../src/lang.js');

const ROOT = path.join(__dirname, '..', '..', '..');
const tmp = () => fs.mkdtempSync(path.join(os.tmpdir(), 'nafas-site-'));
const read = (dir, f) => fs.readFileSync(path.join(dir, f), 'utf8');
const site = readSite(ROOT);
const langs = site.langs.map((l) => l.code);
/** The order of the articles: English first (shown before the script picks one, and to readers without
 * scripts), then the app's order. */
const order = ['en', ...langs.filter((l) => l !== 'en')];

/** The articles of a page, one a language: [{lang, dir, html}]. */
const articles = (html) =>
  [...html.matchAll(/<article class="l" data-l="([^"]+)" lang="[^"]+" dir="(rtl|ltr)"[^>]*>([\s\S]*?)<\/article>/g)].map(
    (m) => ({ lang: m[1], dir: m[2], html: m[3] }));

test('writes the pages', () => {
  const out = tmp();
  build({ root: ROOT, out });
  for (const f of ['index.html', 'privacy.html', 'delete.html', 'firebase.js', 'site.css', 'lang.js', 'delete.js',
    'icon.svg', '.nojekyll']) {
    assert.ok(fs.existsSync(path.join(out, f)), f);
  }
  assert.ok(!fs.existsSync(path.join(out, 'store.html')), 'no store kit unless asked');
  assert.match(read(out, 'firebase.js'), /NafasFirebase/);
  assert.match(read(out, 'icon.svg'), /^<svg[^>]+viewBox=/);
  for (const page of ['index.html', 'privacy.html', 'delete.html']) {
    const html = read(out, page);
    assert.deepEqual(articles(html).map((a) => a.lang), order, `${page}: one article a language, English first`);
    assert.match(html, /<meta name="viewport"/);
    assert.ok(!/\{\w+\}/.test(html), `${page}: every placeholder filled`);
  }
});

test("privacy: every section, the visitor's language first, RTL for aeb and ar, no placeholders", () => {
  const out = tmp();
  build({ root: ROOT, out });
  const html = read(out, 'privacy.html');
  assert.equal(site.sections.at(-1), 'rules');
  assert.ok(!/\{\w+\}/.test(html), 'no placeholders');
  // English shows until lang.js shows the visitor's language (pick, below); without scripts, every language.
  const tags = [...html.matchAll(/<article class="l" data-l="([^"]+)"[^>]*>/g)];
  assert.deepEqual(tags.map((m) => [m[1], / hidden[ >]/.test(m[0])]), order.map((l) => [l, l !== 'en']));
  assert.match(html, /<script src="lang\.js" defer><\/script>/);
  assert.match(html, /<noscript><style>article\.l\[hidden\] \{ display: block !important; \}<\/style><\/noscript>/);
  for (const a of articles(html)) {
    const s = site.strings[a.lang];
    assert.equal(a.dir, a.lang === 'aeb' || a.lang === 'ar' ? 'rtl' : 'ltr', a.lang);
    const titles = [...a.html.matchAll(new RegExp(`<h2 id="${a.lang}-(\\w+)">([^<]*)</h2>`, 'g'))];
    assert.deepEqual(titles.map((m) => m[1]), site.sections, a.lang);
    assert.ok(a.html.includes(s['priv.title']), a.lang);
    assert.equal((a.html.match(/<li>/g) || []).length, s['com.rules'].split('\n').length, `${a.lang}: the rules`);
    assert.ok(a.html.includes(`href="${site.info.deleteUrl}"`), `${a.lang}: the delete page is a link`);
    assert.ok(a.html.includes(`href="${site.info.contact}"`), `${a.lang}: how to reach us is a link`);
  }
});

test('escapes every string and sets the direction', () => {
  const out = tmp();
  const strings = structuredClone(site.strings);
  strings.en['priv.who'] = 'Who <b>&"x"\'</b> {contact}';
  strings.en['web.delT'] = '<script>alert(1)</script>';
  build({ root: ROOT, out, i18n: strings });
  const privacy = read(out, 'privacy.html'), del = read(out, 'delete.html');
  assert.ok(privacy.includes('Who &lt;b&gt;&amp;&quot;x&quot;&#39;&lt;/b&gt;'), 'escaped');
  assert.ok(!privacy.includes('<b>&"x"'), 'not raw');
  assert.ok(del.includes('&lt;script&gt;alert(1)&lt;/script&gt;') && !del.includes('<script>alert'), 'escaped');
  const ar = articles(privacy).find((a) => a.lang === 'ar');
  assert.equal(ar.dir, 'rtl');
});

test('the home page sends people to Google Play, never to a free APK: "soon" until the listing is up', () => {
  assert.equal(site.info.playUrl, 'https://play.google.com/store/apps/details?id=com.nafas.app');
  for (const onPlay of [false, true]) {
    const out = tmp();
    build({ root: ROOT, out, onPlay });
    const html = read(out, 'index.html');
    assert.ok(!/\.apk\b|releases\//i.test(html), 'no APK to download');
    for (const a of articles(html)) {
      const s = site.strings[a.lang];
      assert.ok(s['web.get'] && s['web.soon'], `${a.lang}: the words`);
      const get = `<a class="get" href="${esc(site.info.playUrl)}">${esc(s['web.get'])}</a>`;
      const soon = `<p class="get soon">${esc(s['web.soon'])}</p>`;
      assert.equal(a.html.includes(get), onPlay, `${a.lang}: the link to Google Play once Nafas is there`);
      assert.equal(a.html.includes(soon), !onPlay, `${a.lang}: "soon on Google Play" before`);
    }
  }
});

test("delete page carries every language's strings", () => {
  const out = tmp();
  build({ root: ROOT, out });
  const html = read(out, 'delete.html');
  const keys = ['del.askT', 'del.ask', 'del.done', 'web.gone', 'acc.many', 'com.err', 'acc.busy', 'acc.resetSent',
    'del.btn', 'acc.forgot'];
  for (const a of articles(html)) {
    const form = /<form[^>]*class="del"[^>]*>/.exec(a.html);
    assert.ok(form, `${a.lang}: the form`);
    for (const k of keys) {
      const v = site.strings[a.lang][k];
      assert.ok(v, `${a.lang} ${k}`);
      const attr = v.replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
      assert.ok(a.html.includes(attr), `${a.lang}: ${k}`);
    }
  }
  assert.match(html, /<script type="application\/json" id="fbconf">\{"apiKey":"[^"]+"/);
  assert.match(html, /<script src="firebase\.js" defer><\/script>/);
});

test('store page only with --store: the listing texts and pictures of each language', () => {
  const out = tmp(), store = tmp();
  fs.writeFileSync(path.join(store, 'icon.png'), 'png');
  fs.mkdirSync(path.join(store, 'en-US', 'phoneScreenshots'), { recursive: true });
  fs.writeFileSync(path.join(store, 'en-US', 'featureGraphic.png'), 'png');
  fs.writeFileSync(path.join(store, 'en-US', 'phoneScreenshots', '1.png'), 'png');
  build({ root: ROOT, out, store });
  const html = read(out, 'store.html');
  assert.match(html, /<meta name="robots" content="noindex">/);
  assert.ok(fs.existsSync(path.join(out, 'store', 'en-US', 'phoneScreenshots', '1.png')));
  assert.ok(html.includes('src="store/en-US/featureGraphic.png"'));
  assert.ok(html.includes('src="store/icon.png"'));
});

test("the visitor's language: Tunisia's Arabic, then each language they read, else English", () => {
  assert.equal(pick(['ar-TN', 'fr'], langs), 'aeb');
  assert.equal(pick(['ar-EG'], langs), 'ar');
  assert.equal(pick(['de-AT', 'en'], langs), 'de');
  assert.equal(pick(['pt-BR'], langs), 'pt');
  assert.equal(pick(['ja', 'it'], langs), 'it');
  assert.equal(pick(['ja'], langs), 'en');
  assert.equal(pick([], langs), 'en');
  assert.equal(pick(['fr'], langs, 'tr'), 'tr', 'a language chosen on the page wins');
  assert.equal(pick(['fr'], langs, 'xx'), 'fr', 'an unknown choice is ignored');
});
