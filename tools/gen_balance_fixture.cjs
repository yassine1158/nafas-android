// Writes test/fixtures/balance.json: where Chromium's `text-wrap: balance` (the web app's h1, h2, h3)
// breaks the lines of the app's texts, for lib/ui/widgets.dart's balanceLines to be compared with.
// Each case is a text of one language set as the web app's h1 (700 30px Sora, Noto Kufi Arabic for
// Arabic, letter-spacing -.02em) in a box of a given width, with the lines Chromium made and, for
// each space where a line may break, the advance from the start of the text to the end of the text
// before the space and to the start of the text after it, as Chromium measured them.
// Texts that could break anywhere but at a space (a hyphen, a dash, a slash...) are left out.
// Needs Playwright (require('playwright')).
'use strict';
const http = require('http'), fs = require('fs'), path = require('path');
const { chromium } = require('playwright');

const ROOT = path.join(__dirname, '../app/src/main/assets/www');
const I18N = path.join(__dirname, '../assets/i18n');
const OUT = path.join(__dirname, '../test/fixtures/balance.json');
const LANGS = ['aeb', 'ar', 'en', 'fr', 'es', 'de', 'it', 'tr', 'pt', 'aeb-latn'];
const RTL = new Set(['aeb', 'ar']);
const WIDTHS = [324, 220];
const PER = 12; // cases a language has at each width
// Letters, marks, digits, spaces that never break and punctuation that only breaks next to a space.
const PLAIN = /^[\p{L}\p{M}\p{N} \u00a0\u202f.,'’"?!:;¿¡،؟]+$/u;
const TYPES = { '.html': 'text/html', '.css': 'text/css', '.woff2': 'font/woff2' };

function serve() {
  return new Promise(ok => {
    const srv = http.createServer((q, r) => {
      const f = path.join(ROOT, decodeURIComponent(q.url.split('?')[0]));
      if (!f.startsWith(ROOT)) { r.writeHead(403); r.end(); return; }
      fs.readFile(f, (e, b) => {
        if (e) { r.writeHead(404); r.end(); return; }
        r.writeHead(200, { 'content-type': TYPES[path.extname(f)] || 'application/octet-stream' });
        r.end(b);
      });
    }).listen(0, '127.0.0.1', () => ok(srv));
  });
}

// In the page: the lines of `text` in a heading `width` wide, balanced or not, and the advances at
// its spaces measured on one unbroken line.
function measure({ text, width, rtl }) {
  const style = 'font:700 30px Sora,"Noto Kufi Arabic",system-ui,sans-serif;letter-spacing:-.6px;margin:0;';
  const lines = wrap => {
    const h = document.createElement('h1');
    h.dir = rtl ? 'rtl' : 'ltr';
    h.style.cssText = `${style}width:${width}px;text-wrap:${wrap};position:absolute;top:0;left:0`;
    h.textContent = text;
    document.body.appendChild(h);
    const node = h.firstChild, range = document.createRange(), out = [];
    let line = '', top = null;
    for (let i = 0; i < node.length; i++) {
      range.setStart(node, i);
      range.setEnd(node, i + 1);
      const r = range.getClientRects()[0];
      const y = r ? Math.round(r.top) : top;
      if (text[i] !== ' ' && top !== null && y !== top) { out.push(line.trim()); line = ''; }
      if (text[i] !== ' ') top = y;
      line += text[i];
    }
    out.push(line.trim());
    h.remove();
    return out;
  };
  const ruler = document.createElement('span');
  ruler.dir = rtl ? 'rtl' : 'ltr';
  ruler.style.cssText = `${style}white-space:pre;position:absolute;top:200px;left:0`;
  ruler.textContent = text;
  document.body.appendChild(ruler);
  const node = ruler.firstChild, range = document.createRange();
  const advance = n => {
    range.setStart(node, 0);
    range.setEnd(node, n);
    let w = 0;
    for (const r of range.getClientRects()) w += r.width;
    return Math.round(w * 1000) / 1000;
  };
  const breaks = [];
  for (let i = 0; i < text.length; i++) if (text[i] === ' ') breaks.push([advance(i), advance(i + 1)]);
  const total = advance(text.length);
  ruler.remove();
  return { balanced: lines('balance'), greedy: lines('wrap'), breaks, total };
}

(async () => {
  const srv = await serve();
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.goto(`http://127.0.0.1:${srv.address().port}/index.html`);
  await page.evaluate(async () => {
    document.body.innerHTML = '';
    await document.fonts.load('700 30px Sora', 'aé');
    await document.fonts.load('700 30px "Noto Kufi Arabic"', 'ب');
    await document.fonts.ready;
  });
  const cases = [];
  for (const lang of LANGS) {
    const str = JSON.parse(fs.readFileSync(path.join(I18N, `${lang}.json`), 'utf8'));
    const texts = [...new Set(Object.keys(str).sort().map(k => str[k].trim()))]
      .filter(t => t.length >= 12 && t.length <= 160 && PLAIN.test(t) && !t.includes('  '));
    for (const width of WIDTHS) {
      let n = 0;
      for (const text of texts) {
        if (n >= PER) break;
        const m = await page.evaluate(measure, { text, width, rtl: RTL.has(lang) });
        const lines = m.balanced.length;
        if (lines < 2 || lines > 6) continue;
        // Every line must end at a space, balanced or not, so the spaces are all the places to break.
        const joined = l => l.join(' ');
        if (joined(m.balanced) !== text || joined(m.greedy) !== text) continue;
        cases.push({ lang, text, width, size: 30, breaks: m.breaks, total: m.total, lines: m.balanced, greedy: m.greedy });
        n++;
      }
    }
  }
  await browser.close();
  srv.close();
  fs.writeFileSync(OUT, JSON.stringify({ chromium: browser.version(), cases }, null, 0) + '\n');
  const changed = cases.filter(c => c.lines.join('\n') !== c.greedy.join('\n')).length;
  console.log(`${cases.length} cases, ${changed} balanced differently from plain wrapping -> ${path.relative(process.cwd(), OUT)}`);
})();
