// Brings the web app's texts to the Flutter app: loads i18n.js and lang/*.js in the page's order
// and writes assets/i18n/<lang>.json (one per language, keys sorted), plus
// test/fixtures/i18n_vectors.json (every text with {values} filled in, and the day words) for
// test/i18n_test.dart.
// After this first run the JSON files are the Flutter app's texts: add new texts there, in all
// 10 languages. Running it again would replace them, so it stops unless given --force.
'use strict';
const fs = require('fs');
const path = require('path');

const www = path.join(__dirname, '..', 'app', 'src', 'main', 'assets', 'www');
const I = require(path.join(www, 'i18n.js'));
for (const f of ['aeb', 'ar', 'es', 'de', 'it', 'tr', 'pt', 'extra']) require(path.join(www, 'lang', f + '.js'));

const dir = path.join(__dirname, '..', 'assets', 'i18n');
const codes = I.LANGS.map(l => l.code);
if (!process.argv.includes('--force') && codes.some(c => fs.existsSync(path.join(dir, c + '.json')))) {
  console.error('assets/i18n already has the texts (they may have changed since); use --force to replace them');
  process.exit(1);
}
fs.mkdirSync(dir, { recursive: true });
const en = Object.keys(I.STR.en);
for (const c of codes) {
  const s = I.STR[c];
  const keys = Object.keys(s).sort();
  if (keys.length !== en.length || en.some(k => typeof s[k] !== 'string' || !s[k])) throw new Error(c + ' lacks texts');
  fs.writeFileSync(path.join(dir, c + '.json'), JSON.stringify(Object.fromEntries(keys.map(k => [k, s[k]])), null, 1) + '\n');
}

// Sample values for every {name} the texts use.
const sample = { date: '3 Jan', n: 7, money: '€5.00', total: 12, time: '10:30', src: 'WHO', h: 2, name: 'Sami', chem: 'tar', thing: 'coffee', email: 'a@b.tn' };
const v = { t: [], dayWord: [] };
for (const c of codes) {
  for (const k of en) {
    const names = [...I.STR[c][k].matchAll(/\{(\w+)\}/g)].map(m => m[1]);
    if (!names.length) continue;
    const vars = {};
    for (const n of names) if (n in sample) vars[n] = sample[n];
    v.t.push({ lang: c, key: k, vars, out: I.t(c, k, vars) });
  }
  for (const n of [0, 1, 2, 3, 4, 10, 11, 12, 21, 100]) v.dayWord.push({ lang: c, n, out: I.dayWord(c, n) });
}
fs.writeFileSync(path.join(__dirname, '..', 'test', 'fixtures', 'i18n_vectors.json'), JSON.stringify(v) + '\n');
console.log('wrote', codes.length, 'languages x', en.length, 'texts;', v.t.length, 'filled texts,', v.dayWord.length, 'day words');
