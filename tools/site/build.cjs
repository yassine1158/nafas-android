// Builds the website, served by GitHub Pages from the gh-pages branch: the home page, the privacy policy and the
// page that deletes a community account, in the app's ten languages and from the app's own texts
// (assets/i18n/<lang>.json, the privacy sections of lib/ui/privacy.dart, the links of lib/app_info.dart and the
// project of lib/community/firebase_config.dart), so the site and the app always say the same thing.
// With --store <dir> (the pictures test_store draws), also store.html: the Play listing's texts and pictures on
// one page to copy from, kept out of search engines.
// The home page sends people to Google Play (playUrl in lib/app_info.dart), where Nafas is sold: with --on-play,
// once its listing is up, a link to it; without, "soon on Google Play". No APK: Nafas is not given away.
// Usage: node tools/site/build.cjs --out <dir> [--store <dir>] [--on-play]   (after npm ci in tools/site)
'use strict';
const fs = require('fs');
const path = require('path');

const HERE = __dirname;
const OWNER = 'Yassine Chaabane (ArmaDev)';
/** The locale each app language writes dates in (the app's own, from the web app's i18n.js). */
const LOCALE = {
  aeb: 'ar-TN', ar: 'ar-u-nu-latn', en: 'en-GB', fr: 'fr-FR', es: 'es', de: 'de-DE', it: 'it-IT', tr: 'tr-TR',
  pt: 'pt-BR', 'aeb-latn': 'fr-TN',
};
/** The language tag of each app language, for lang="…". */
const TAG = { 'aeb-latn': 'aeb-Latn' };
/** The language Firebase writes the password reset email in (as the app's community.dart _mailLang). */
const MAIL_LANG = { aeb: 'ar', 'aeb-latn': 'fr' };
const RTL = new Set(['aeb', 'ar']);
const FONTS = ['Figtree-400.ttf', 'Figtree-600.ttf', 'Sora-600.ttf', 'IBMPlexSansArabic-400.ttf',
  'IBMPlexSansArabic-600.ttf', 'NotoKufiArabic-600.ttf', 'OFL-Figtree.txt', 'OFL-Sora.txt',
  'OFL-IBMPlexSansArabic.txt', 'OFL-NotoKufiArabic.txt'];
const STORE_LOCALES = ['en-US', 'ar', 'fr-FR', 'es-ES', 'de-DE', 'it-IT', 'tr-TR', 'pt-BR'];

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);

/** [text] with each {name} filled, escaped; a name in [links] becomes that link ([href, words]). */
function fill(text, vars = {}, links = {}) {
  return String(text).split(/(\{\w+\})/).map((part) => {
    const m = /^\{(\w+)\}$/.exec(part);
    if (!m) return esc(part);
    const k = m[1];
    if (k in links) return link(...links[k]);
    if (!(k in vars)) throw new Error(`no value for {${k}} in: ${text}`);
    return esc(vars[k]);
  }).join('');
}

/** A link to [href] that says [words], left to right even inside Arabic. */
const link = (href, words) => `<a href="${esc(href)}" dir="ltr">${esc(words)}</a>`;

/** A web address as it is shown: without https:// and the last slash. */
const shown = (url) => url.replace(/^https:\/\//, '').replace(/\/$/, '');

/** Paragraphs, one a line of [text]. */
const paras = (text, vars, links) => String(text).split('\n').map((l) => `<p>${fill(l, vars, links)}</p>`).join('\n');

function need(what, m) {
  if (!m) throw new Error(`build.cjs can't find ${what}: the app's file changed, update build.cjs`);
  return m;
}

/** What the site is made from, read from the app. */
function readSite(root) {
  const read = (p) => fs.readFileSync(path.join(root, p), 'utf8');
  const langs = [...read('lib/i18n/i18n.dart').matchAll(/\(code: '([^']+)', label: '([^']+)'\)/g)]
    .map((m) => ({ code: m[1], label: m[2] }));
  need('the languages in lib/i18n/i18n.dart', langs.length >= 10);
  const strings = Object.fromEntries(langs.map((l) => [l.code, JSON.parse(read(`assets/i18n/${l.code}.json`))]));
  const list = need('privacySections in lib/ui/privacy.dart',
    /const privacySections = \[([^\]]*)\]/.exec(read('lib/ui/privacy.dart')))[1];
  const sections = [...list.matchAll(/'(\w+)'/g)].map((m) => m[1]);
  const info = {};
  for (const m of read('lib/app_info.dart').matchAll(/^const (\w+) = '([^']*)';/gm)) {
    info[m[1]] = m[2].replace(/\$\{(\w+)\}/g, (_, k) => need(`${k} in lib/app_info.dart`, info[k]));
  }
  for (const k of ['siteUrl', 'privacyUrl', 'deleteUrl', 'playUrl', 'issuesUrl', 'privacyDate']) {
    need(`${k} in lib/app_info.dart`, info[k]);
  }
  need('contactEmail in lib/app_info.dart', 'contactEmail' in info);
  // privacyContact: the email when there is one, else the issues page.
  info.contact = info.contactEmail ? `mailto:${info.contactEmail}` : info.issuesUrl;
  info.contactWords = info.contactEmail || shown(info.issuesUrl);
  const conf = need('firebaseConfig in lib/community/firebase_config.dart',
    /const firebaseConfig = FirebaseConfig\(([\s\S]*?)\);/.exec(read('lib/community/firebase_config.dart')))[1];
  const firebase = Object.fromEntries([...conf.matchAll(/(\w+): '([^']*)'/g)].map((m) => [m[1], m[2]]));
  need('the apiKey of firebaseConfig', firebase.apiKey);
  return { langs, strings, sections, info, firebase };
}

/** The date [iso] (yyyy-mm-dd) as the app writes it in [lang] (dateStyle medium). */
const dateIn = (iso, lang) =>
  new Intl.DateTimeFormat(LOCALE[lang] || 'en-GB', { dateStyle: 'medium' }).format(new Date(`${iso}T12:00:00`));

/** One page: the bar, then [body](lang, t) once a language, each in its own article. English comes first and
 * is the one shown until lang.js shows the visitor's language; without scripts every language shows. */
function page(site, file, { title, description, body, head = '', canonical = true }) {
  const order = [...site.langs.filter((l) => l.code === 'en'), ...site.langs.filter((l) => l.code !== 'en')];
  const articles = order.map(({ code }) => {
    const s = site.strings[code];
    const t = (k) => {
      if (!(k in s) || s[k] === '') throw new Error(`${code}: no text for ${k}`);
      return s[k];
    };
    return `<article class="l" data-l="${esc(code)}" lang="${esc(TAG[code] || code)}" dir="${RTL.has(code) ? 'rtl' : 'ltr'}"` +
      `${code === 'en' ? '' : ' hidden'} ` +
      `data-title="${esc(title(t))}" data-lang-label="${esc(t('pf.lang'))}">\n${body(code, t)}\n${footer(site, t)}\n</article>`;
  });
  const en = site.strings.en;
  const enT = (k) => en[k];
  const options = site.langs.map((l) => `<option value="${esc(l.code)}">${esc(l.label)}</option>`).join('');
  return `<!DOCTYPE html>
<html lang="en" dir="ltr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title(enT))}</title>
<meta name="description" content="${esc(description(enT))}">
${canonical ? `<link rel="canonical" href="${esc(site.info.siteUrl + (file === 'index.html' ? '' : file))}">\n` : ''}<link rel="icon" href="icon.svg" type="image/svg+xml">
<meta name="theme-color" content="#1846D1">
<link rel="stylesheet" href="site.css">
<noscript><style>article.l[hidden] { display: block !important; }</style></noscript>
<script src="lang.js" defer></script>
${head}</head>
<body>
<header class="bar">
<a class="brand" href="./"><img src="icon.svg" alt="" width="34" height="34"><span>Nafas</span></a>
<select id="lang" hidden>${options}</select>
</header>
<main>
${articles.join('\n')}
</main>
</body>
</html>
`;
}

function footer(site, t) {
  return `<footer class="foot"><nav>` +
    `<a href="privacy.html">${esc(t('priv.title'))}</a>` +
    `<a href="delete.html">${esc(t('del.btn'))}</a>` +
    `<a href="${esc(site.info.contact)}">${esc(t('web.contact'))}</a>` +
    `</nav><p>© ${esc(site.info.privacyDate.slice(0, 4))} ${esc(OWNER)}</p></footer>`;
}

const RING = '<svg class="ring" viewBox="24 24 60 60" aria-hidden="true" focusable="false">' +
  '<path d="M54,32 A22,22 0 1,1 32.5,58.6" fill="none" stroke="currentColor" stroke-width="7" stroke-linecap="round"/>' +
  '<circle class="dot" cx="54" cy="44" r="10"/></svg>';

const ICON = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="18 18 72 72">' +
  '<rect x="18" y="18" width="72" height="72" rx="18" fill="#1846D1"/>' +
  '<path d="M54,32 A22,22 0 1,1 32.5,58.6" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round"/>' +
  '<circle cx="54" cy="44" r="10" fill="#9FE4FF" fill-opacity=".9"/></svg>\n';

function home(site, { onPlay = false } = {}) {
  // Google Play, where Nafas is sold: its listing once it is up, else "soon on Google Play".
  const get = (t) => (onPlay ? `<a class="get" href="${esc(site.info.playUrl)}">${esc(t('web.get'))}</a>`
    : `<p class="get soon">${esc(t('web.soon'))}</p>`);
  return page(site, 'index.html', {
    title: (t) => `Nafas – ${t('intro.s0.t')}`,
    description: (t) => t('intro.s0.sub'),
    body: (code, t) => `<section class="hero">
<div class="pitch">
<h1>${esc(t('intro.s0.t'))}</h1>
<p class="sub">${esc(t('intro.s0.sub'))}</p>
${get(t)}
<p class="note">${esc(t('ob.privacy'))}</p>
</div>
${RING}
</section>
<section class="what">
<p class="lead">${esc(t('ob.intro'))}</p>
<ul class="moments">
${['s3', 's1', 's2'].map((s) => `<li><b>${esc(t(`intro.${s}.n`))}</b><span>${esc(t(`intro.${s}.t`))}</span></li>`).join('\n')}
</ul>
</section>`,
  });
}

function privacy(site) {
  const links = { contact: [site.info.contact, site.info.contactWords], deleteUrl: [site.info.deleteUrl, shown(site.info.deleteUrl)] };
  return page(site, 'privacy.html', {
    title: (t) => `${t('priv.title')} – Nafas`,
    description: (t) => `${t('priv.title')} – Nafas`,
    body: (code, t) => `<header class="band"><h1>${esc(t('priv.title'))}</h1>` +
      `<p class="date">${fill(t('priv.updated'), { date: dateIn(site.info.privacyDate, code) })}</p></header>
<div class="col">
${site.sections.map((s) => {
    const body = s === 'rules'
      ? `<ul class="rules">\n${t('com.rules').split('\n').map((r) => `<li>${esc(r)}</li>`).join('\n')}\n</ul>`
      : paras(t(`priv.${s}`), {}, links);
    return `<section><h2 id="${esc(code)}-${esc(s)}">${esc(t(`priv.${s}.t`))}</h2>\n${body}\n</section>`;
  }).join('\n')}
</div>`,
  });
}

function remove(site) {
  const conf = JSON.stringify(site.firebase).replace(/</g, '\\u003c');
  return page(site, 'delete.html', {
    title: (t) => `${t('web.delT')} – Nafas`,
    description: (t) => t('web.del'),
    head: `<script type="application/json" id="fbconf">${conf}</script>\n` +
      '<script src="firebase.js" defer></script>\n<script src="delete.js" defer></script>\n',
    body: (code, t) => {
      const data = {
        lang: MAIL_LANG[code] || code, 'ask-t': t('del.askT'), ask: t('del.ask'), done: t('del.done'),
        gone: t('web.gone'), 'bad-email': t('acc.badEmail'), many: t('acc.many'), err: t('com.err'),
        busy: t('acc.busy'), 'reset-sent': t('acc.resetSent'),
      };
      const attrs = Object.entries(data).map(([k, v]) => ` data-${k}="${esc(v)}"`).join('');
      const id = (k) => `${esc(code)}-${k}`;
      return `<header class="band"><h1>${esc(t('web.delT'))}</h1></header>
<div class="col">
<p class="lead">${esc(t('web.del'))}</p>
<p>${esc(t('del.ask'))}</p>
<form class="del" novalidate${attrs}>
<label for="${id('email')}">${esc(t('acc.email'))}</label>
<input id="${id('email')}" type="email" autocomplete="username" inputmode="email" dir="ltr" required>
<label for="${id('pass')}">${esc(t('acc.pass'))}</label>
<input id="${id('pass')}" type="password" autocomplete="current-password" dir="ltr" required>
<div class="acts"><button type="submit" class="danger" disabled>${esc(t('del.btn'))}</button>` +
        `<button type="button" class="forgot" disabled>${esc(t('acc.forgot'))}</button></div>
<p class="msg" role="status" aria-live="polite"></p>
</form>
<section><h2 id="${id('keep')}">${esc(t('priv.keep.t'))}</h2>
${paras(t('priv.keep'), {}, { deleteUrl: [site.info.deleteUrl, shown(site.info.deleteUrl)] })}
</section>
</div>`;
    },
  });
}

/** The store kit: each store language's listing texts and pictures, to copy into the Play Console. */
function storeKit(root, store, out) {
  const meta = path.join(root, 'fastlane', 'metadata', 'android');
  const found = new Set([
    ...(fs.existsSync(meta) ? fs.readdirSync(meta) : []),
    ...fs.readdirSync(store).filter((d) => fs.statSync(path.join(store, d)).isDirectory()),
  ]);
  const locales = [...STORE_LOCALES.filter((l) => found.has(l)), ...[...found].filter((l) => !STORE_LOCALES.includes(l)).sort()];
  fs.cpSync(store, path.join(out, 'store'), { recursive: true });
  const text = (l, f) => {
    const p = path.join(meta, l, f);
    return fs.existsSync(p) ? fs.readFileSync(p, 'utf8').trim() : '';
  };
  const img = (rel, alt, cls) => fs.existsSync(path.join(store, rel))
    ? `<img src="store/${esc(rel.split(path.sep).join('/'))}" alt="${esc(alt)}" class="${cls}" loading="lazy">` : '';
  const shots = (l) => {
    const dir = path.join(store, l, 'phoneScreenshots');
    if (!fs.existsSync(dir)) return '';
    return fs.readdirSync(dir).filter((f) => f.endsWith('.png')).sort((a, b) => parseInt(a) - parseInt(b))
      .map((f) => img(path.join(l, 'phoneScreenshots', f), `Screenshot ${parseInt(f)}`, 'shot')).join('');
  };
  const sections = locales.map((l) => `<section class="kit" lang="${esc(l)}" dir="${l === 'ar' ? 'rtl' : 'ltr'}">
<h2 dir="ltr">${esc(l)}</h2>
<dl>
<dt dir="ltr">Title</dt><dd>${esc(text(l, 'title.txt'))}</dd>
<dt dir="ltr">Short description</dt><dd>${esc(text(l, 'short_description.txt'))}</dd>
<dt dir="ltr">Full description</dt><dd class="full">${esc(text(l, 'full_description.txt'))}</dd>
</dl>
${img(path.join(l, 'featureGraphic.png'), 'Feature graphic', 'feature')}
<div class="shots">${shots(l)}</div>
</section>`);
  return `<!DOCTYPE html>
<html lang="en" dir="ltr">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Store kit – Nafas</title>
<link rel="icon" href="icon.svg" type="image/svg+xml">
<link rel="stylesheet" href="site.css">
</head>
<body>
<header class="bar"><a class="brand" href="./"><img src="icon.svg" alt="" width="34" height="34"><span>Nafas</span></a></header>
<main class="kitpage">
<header class="band"><h1>Store kit</h1><p class="date">The Google Play listing of each language: copy the texts, download the pictures.</p></header>
<div class="col wide">
${img('icon.png', 'App icon 512 × 512', 'icon512')}
${sections.join('\n')}
</div>
</main>
</body>
</html>
`;
}

/** Writes the website into [out]: from the app in [root], with [i18n] in place of its texts if given, and the
 * home page linking Google Play if [onPlay]. */
function build({ root = path.join(HERE, '..', '..'), out, store, i18n, onPlay = false } = {}) {
  if (!out) throw new Error('build: no out directory');
  const site = readSite(root);
  if (i18n) site.strings = i18n;
  fs.mkdirSync(out, { recursive: true });
  const write = (f, s) => fs.writeFileSync(path.join(out, f), s);
  write('index.html', home(site, { onPlay }));
  write('privacy.html', privacy(site));
  write('delete.html', remove(site));
  write('icon.svg', ICON);
  write('.nojekyll', '');
  for (const f of ['site.css', 'lang.js', 'delete.js']) fs.copyFileSync(path.join(HERE, 'src', f), path.join(out, f));
  fs.mkdirSync(path.join(out, 'fonts'), { recursive: true });
  for (const f of FONTS) fs.copyFileSync(path.join(root, 'assets', 'fonts', f), path.join(out, 'fonts', f));
  const version = require('firebase/package.json').version;
  require('esbuild').buildSync({
    entryPoints: [path.join(HERE, 'firebase-entry.js')], bundle: true, format: 'iife', globalName: 'NafasFirebase',
    platform: 'browser', target: 'es2020', minify: true, legalComments: 'none', logLevel: 'error',
    banner: { js: `/* Firebase JS SDK ${version} (app, auth, firestore, storage) - Apache License 2.0 - https://github.com/firebase/firebase-js-sdk */` },
    outfile: path.join(out, 'firebase.js'),
  });
  if (store) write('store.html', storeKit(root, store, out));
  return site;
}

module.exports = { build, readSite, esc };

if (require.main === module) {
  const args = process.argv.slice(2);
  const arg = (name) => {
    const i = args.indexOf(name);
    return i >= 0 ? args[i + 1] : undefined;
  };
  const out = arg('--out');
  if (!out) {
    console.error('usage: node tools/site/build.cjs --out <dir> [--store <dir>] [--on-play]');
    process.exit(2);
  }
  const store = arg('--store');
  const onPlay = args.includes('--on-play');
  build({ out: path.resolve(out), store: store && path.resolve(store), onPlay });
  console.log(`site written to ${path.resolve(out)}${store ? ' (with the store kit)' : ''}` +
    (onPlay ? ', linking Google Play' : ', Google Play soon'));
}
