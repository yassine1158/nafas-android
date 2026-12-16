// Checks that every label the app uses exists in all 10 languages.
// Usage: node tools/check_labels.js
// Finds keys in index.html (data-t, data-tp, data-ta) and in the scripts (t('key'), and quoted
// 'prefix.key' strings for the prefixes below), then looks them up in I.STR of every language.
const fs = require('fs'), path = require('path');
const www = path.join(__dirname, '..', 'app/src/main/assets/www');
global.self = global; global.window = global;
const I = require(path.join(www, 'i18n.js'));
for (const f of ['aeb', 'ar', 'es', 'de', 'it', 'tr', 'pt']) require(path.join(www, 'lang', f + '.js'));
require(path.join(www, 'lang/extra.js'));

const html = fs.readFileSync(path.join(www, 'index.html'), 'utf8');
const scripts = [...html.matchAll(/<script src="([^"]+\.js)"/g)].map(m => m[1]).filter(s => !/^(core|i18n|rig)\.js$|^lang\//.test(s));
const keys = new Set();
for (const m of html.matchAll(/data-t[pa]?="([^"]+)"/g)) keys.add(m[1]);
const PREFIX = /^(acc|com|c|dr|mod|pf|nav|me|toast|mood)\./;
for (const s of scripts) {
  const src = fs.readFileSync(path.join(www, s), 'utf8');
  for (const m of src.matchAll(/\bt\('([A-Za-z0-9_.-]+)'/g)) if (!m[1].endsWith('.')) keys.add(m[1]); // 'mood.' + x: built at run time
  for (const m of src.matchAll(/'([a-z]+\.[A-Za-z0-9_.]+)'/g)) if (PREFIX.test(m[1]) && !m[1].endsWith('.')) keys.add(m[1]);
}
const langs = Object.keys(I.STR);
let bad = 0;
for (const k of [...keys].sort()) {
  const miss = langs.filter(l => !(I.STR[l] && typeof I.STR[l][k] === 'string' && I.STR[l][k]));
  if (miss.length) { bad++; console.log(`${k}: missing in ${miss.join(', ')}`); }
}
console.log(`${keys.size} keys checked in ${langs.length} languages (${langs.join(', ')}): ${bad ? bad + ' missing' : 'all present'}`);
process.exit(bad ? 1 : 0);
