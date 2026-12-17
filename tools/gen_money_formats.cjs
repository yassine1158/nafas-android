// Writes assets/money/formats.json: how the web app wrote money in each language (via the
// browser's Intl), so lib/core/money_format.dart writes it exactly the same way.
// For each language: grouping and decimal marks and when grouping starts; for each currency:
// the text before and after the number, and how many decimals it has.
'use strict';
const fs = require('fs');
const path = require('path');
const C = require('../app/src/main/assets/www/core.js');
const I = require('../app/src/main/assets/www/i18n.js');

const LANGS = C.LANGS;
const opts = currency => ({ style: 'currency', currency, currencyDisplay: 'narrowSymbol' });

function split(locale, currency, n) {
  const parts = new Intl.NumberFormat(locale, opts(currency)).formatToParts(n);
  const isNum = p => ['integer', 'group', 'decimal', 'fraction'].includes(p.type);
  const first = parts.findIndex(isNum);
  let last = parts.length - 1;
  while (!isNum(parts[last])) last--;
  return {
    pre: parts.slice(0, first).map(p => p.value).join(''),
    suf: parts.slice(last + 1).map(p => p.value).join(''),
    grp: (parts.find(p => p.type === 'group') || {}).value,
    dec: (parts.find(p => p.type === 'decimal') || {}).value,
  };
}

const out = { langs: {}, frac: {}, fmt: {}, unknown: {} };
for (const c of C.CURRENCIES) out.frac[c] = new Intl.NumberFormat('en', opts(c)).resolvedOptions().maximumFractionDigits;
for (const lang of LANGS) {
  const locale = I.locale(lang);
  const big = split(locale, 'EUR', 1234567.5);
  const four = new Intl.NumberFormat(locale, opts('EUR')).formatToParts(1234.5).some(p => p.type === 'group');
  // What comes before a negative number (Arabic: a left-to-right mark, then the minus).
  const negParts = new Intl.NumberFormat(locale, { maximumFractionDigits: 2 }).formatToParts(-1);
  const neg = negParts.slice(0, negParts.findIndex(p => p.type === 'integer')).map(p => p.value).join('');
  out.langs[lang] = { locale, grp: big.grp, dec: big.dec, minGroup: four ? 1 : 2, neg };
  out.fmt[lang] = {};
  for (const c of C.CURRENCIES) {
    const s = split(locale, c, 1234567.5);
    if (s.grp !== big.grp || (out.frac[c] > 0 && s.dec !== big.dec)) throw new Error('marks differ for ' + lang + ' ' + c);
    out.fmt[lang][c] = [s.pre, s.suf];
    // A negative amount: the same text with neg first, or right after a leading right-to-left mark.
    const pos = new Intl.NumberFormat(locale, opts(c)).format(1234567.5);
    const want = pos.startsWith('\u200f') ? '\u200f' + neg + pos.slice(1) : neg + pos;
    if (new Intl.NumberFormat(locale, opts(c)).format(-1234567.5) !== want) throw new Error('minus differs for ' + lang + ' ' + c);
  }
  // A well-formed code the browser doesn't know: it is written as the code itself, 2 decimals.
  const u = split(locale, 'XYZ', 1234567.5);
  out.unknown[lang] = [u.pre.replace('XYZ', '¤'), u.suf.replace('XYZ', '¤')];
}
const file = path.join(__dirname, '..', 'assets', 'money', 'formats.json');
fs.mkdirSync(path.dirname(file), { recursive: true });
fs.writeFileSync(file, JSON.stringify(out) + '\n');
console.log('wrote', path.relative(process.cwd(), file), fs.statSync(file).size, 'bytes');
