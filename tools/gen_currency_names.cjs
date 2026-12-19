// Writes assets/money/names.json: what the web app's currency picker (js/features/currency.js) got
// from the browser's Intl for every currency: its name in each of the app's languages, its English
// name (the search looks at both), and its narrow symbol where that is not the code itself.
// It also writes how currency.js folded a search (lower case, accents and Arabic vowel marks
// dropped) for the letters of the app's languages, since Dart has no Unicode decomposition; test/fixtures/currency_search.json has names and letters folded by JavaScript and
// what some searches found, for test/currency_names_test.dart to compare with the Dart side.
'use strict';
const fs = require('fs');
const path = require('path');
const C = require('../app/src/main/assets/www/core.js');
const I = require('../app/src/main/assets/www/i18n.js');

// currency.js, word for word.
const fold = v => String(v).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f\u064b-\u0652\u0640]/g, '');
function curName(c, k) {
  let n = '';
  try { n = new Intl.DisplayNames([k], { type: 'currency' }).of(c); } catch (e) { n = ''; }
  return n && n !== c ? n : '';
}
function curSym(c, k) {
  let v = '';
  try {
    const part = new Intl.NumberFormat(k, { style: 'currency', currency: c, currencyDisplay: 'narrowSymbol' }).formatToParts(1).find(x => x.type === 'currency');
    v = part && part.value !== c ? part.value : '';
  } catch (e) { v = ''; }
  return v;
}

const out = { names: {}, sym: {}, en: {}, fold: {} };
for (const lang of C.LANGS) {
  const k = I.locale(lang);
  out.names[lang] = {};
  out.sym[lang] = {};
  for (const c of C.CURRENCIES) {
    const n = curName(c, k), s = curSym(c, k);
    if (n) out.names[lang][c] = n;
    if (s) out.sym[lang][c] = s;
  }
}
for (const c of C.CURRENCIES) { const n = curName(c, 'en'); if (n) out.en[c] = n; }

// Letters people type in the app's languages: Latin with accents, Greek, Cyrillic, Arabic.
const ranges = [[0x80, 0x24f], [0x370, 0x3ff], [0x400, 0x4ff], [0x600, 0x6ff], [0x1e00, 0x1eff]];
const letters = [];
for (const [a, b] of ranges) for (let cp = a; cp <= b; cp++) letters.push(String.fromCodePoint(cp));
// Each of them that folds to something else (Dart's own lower case is older Unicode than V8's).
for (const ch of letters) {
  const f = fold(ch);
  if (f !== ch) out.fold[ch.codePointAt(0)] = f;
}

const root = path.join(__dirname, '..');
fs.writeFileSync(path.join(root, 'assets/money/names.json'), JSON.stringify(out));
const names = new Set();
for (const l of Object.values(out.names)) for (const n of Object.values(l)) names.add(n);
for (const n of Object.values(out.en)) names.add(n);
const folds = [...names, ...letters, 'Dólar ESTADOUNIDENSE', 'İSTANBUL', 'دُولَار', 'ـدينار'].map(s => [s, fold(s)]);
// currency.js's search (renderCurList) for a few queries in each language.
const searches = [];
for (const lang of C.LANGS) {
  for (const query of ['tnd', ' Dolar ', 'DINAR', 'دينار', 'دولار', 'etats', 'türk', 'livre', 'franc', 'yen', 'zzzz', 'é']) {
    const q = fold(query.trim()), k = I.locale(lang);
    const hit = C.CURRENCIES.filter(c => fold(c).includes(q) || fold(curName(c, k)).includes(q) || fold(curName(c, 'en')).includes(q));
    searches.push([lang, query, hit]);
  }
}
fs.writeFileSync(path.join(root, 'test/fixtures/currency_search.json'), JSON.stringify({ folds, searches }));
console.log('names.json:', Object.keys(out.fold).length, 'fold letters;', folds.length, 'folds and', searches.length, 'searches to test');
