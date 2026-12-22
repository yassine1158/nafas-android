// Writes assets/i18n/formats.json: how the web app wrote money, numbers and dates in each language
// (via the browser's Intl, which Node shares), so lib/core/formats.dart writes them exactly the same
// way. For each language: grouping and decimal marks and when grouping starts, the text around a
// percent, the patterns of its dates; for each currency: the text before and after the number, and
// how many decimals it has.
// For the community: how long ago something was (js/community/data.js ago: Intl.RelativeTimeFormat,
// short, "now" to "6 days ago", then the day and month).
// It also writes test/fixtures/format_vectors.json, what the web app wrote for sample numbers and
// times, for test/formats_test.dart and test/community_frame_test.dart. Run with the same time zone as the Dart tests:
//   TZ=Europe/Paris node tools/gen_formats.cjs
'use strict';
const fs = require('fs');
const path = require('path');
const C = require('../app/src/main/assets/www/core.js');
const I = require('../app/src/main/assets/www/i18n.js');

if (process.env.TZ !== 'Europe/Paris') { console.error('Run with TZ=Europe/Paris'); process.exit(1); }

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

// The web app's number formats (js/app/base.js fmtInt, fmt1, pct).
const fmtInt = (locale, n) => new Intl.NumberFormat(locale, { maximumFractionDigits: 0 }).format(Math.floor(n));
const fmt1 = (locale, n) => new Intl.NumberFormat(locale, { maximumFractionDigits: 1 }).format(Math.floor(n * 10) / 10);
const pct = (locale, f) => new Intl.NumberFormat(locale, { style: 'percent', maximumFractionDigits: 0 }).format(f);

// Its date formats: a date and time (Today's "since"), a date (the money goal).
// Dates with the time, dates, and for the progress page: the weekday, the month and the hour alone.
const DATES = {
  dt: { dateStyle: 'medium', timeStyle: 'short' }, d: { dateStyle: 'medium' },
  wd: { weekday: 'short' }, mo: { month: 'short' }, hm: { hour: '2-digit', minute: '2-digit', hourCycle: 'h23' },
  dm: { day: 'numeric', month: 'short' },
};

// js/community/data.js ago, with the time now given.
function ago(locale, at, now) {
  const s = Math.max(0, (now - at) / 1000);
  try {
    const rtf = new Intl.RelativeTimeFormat(locale, { numeric: 'auto', style: 'short' });
    if (s < 60) return rtf.format(0, 'second');
    if (s < 3600) return rtf.format(-Math.floor(s / 60), 'minute');
    if (s < 86400) return rtf.format(-Math.floor(s / 3600), 'hour');
    if (s < 7 * 86400) return rtf.format(-Math.floor(s / 86400), 'day');
  } catch (e) { /* no relative format here */ }
  return new Date(at).toLocaleDateString(locale, { day: 'numeric', month: 'short' });
}
// Times before a fixed now: each step of ago, both sides of each limit, a time to come, part of a ms,
// and one too far back for a date.
const AGO_NOW = new Date(2026, 11, 19, 15, 30, 20).getTime();
const S = 1000, MIN = 60 * S, HR = 60 * MIN, DY = 24 * HR;
const AGO_BACK = [0, 999, 59 * S + 999, MIN, MIN + S, 5 * MIN, 59 * MIN + 59 * S, HR, 3 * HR, 23 * HR + 59 * MIN,
  DY, 2 * DY - 1, 2 * DY, 3 * DY, 6 * DY + 23 * HR, 7 * DY, 30 * DY, 400 * DY, -5 * MIN, 90 * S + 0.5];

// The pattern of a date format, in the letters of ICU patterns: d dd M MM MMM EEE y H HH h hh mm a,
// and text in single quotes. Read from 3 March 2027, 09:07, where every field shows whether it is
// padded, and checked below on many times.
function pattern(locale, o) {
  const f = new Intl.DateTimeFormat(locale, o);
  const h12 = /h1[12]/.test(f.resolvedOptions().hourCycle || '');
  const at = new Date(2027, 2, 3, 9, 7);
  // format() writes a plain space where formatToParts() gives a narrow no-break one (before "AM").
  const plain = !f.format(at).includes('\u202f');
  return f.formatToParts(at).map(({ type, value: v }) => {
    const value = type === 'literal' && plain ? v.replace(/\u202f/g, ' ') : v;
    const two = value.length === 2;
    switch (type) {
      case 'day': return two ? 'dd' : 'd';
      case 'month': return /^\d+$/.test(value) ? (two ? 'MM' : 'M') : 'MMM';
      case 'weekday': return 'EEE';
      case 'year': if (value !== '2027') throw new Error('year ' + value); return 'y';
      case 'hour': return (h12 ? 'h' : 'H').repeat(two ? 2 : 1);
      case 'minute': return 'mm';
      case 'dayPeriod': return 'a';
      case 'literal': return "'" + value.replace(/'/g, "''") + "'";
      default: throw new Error(locale + ': no letter for ' + type);
    }
  }).join('');
}

// What a pattern says, as the Dart side reads it: fields and quoted text.
function tokens(p) {
  const out = [];
  for (let i = 0; i < p.length;) {
    if (p[i] === "'") {
      let s = '', j = i + 1;
      for (; j < p.length; j++) {
        if (p[j] === "'") { if (p[j + 1] === "'") { s += "'"; j++; continue; } break; }
        s += p[j];
      }
      out.push({ text: s }); i = j + 1;
    } else {
      let j = i;
      while (p[j] === p[i]) j++;
      out.push({ field: p.slice(i, j) }); i = j;
    }
  }
  return out;
}

function render(fmt, ms) {
  const d = new Date(ms), pad = n => String(n).padStart(2, '0');
  const h = d.getHours(), h12 = h % 12 || 12;
  return tokens(fmt.pattern).map(t => {
    if ('text' in t) return t.text;
    switch (t.field) {
      case 'd': return String(d.getDate());
      case 'dd': return pad(d.getDate());
      case 'M': return String(d.getMonth() + 1);
      case 'MM': return pad(d.getMonth() + 1);
      case 'MMM': return fmt.months[d.getMonth()];
      case 'EEE': return fmt.weekdays[(d.getDay() + 6) % 7];
      case 'y': return String(d.getFullYear());
      case 'H': return String(h);
      case 'HH': return pad(h);
      case 'h': return String(h12);
      case 'hh': return pad(h12);
      case 'mm': return pad(d.getMinutes());
      case 'a': return h < 12 ? fmt.am : fmt.pm;
      default: throw new Error('field ' + t.field);
    }
  }).join('');
}

// Times to check the patterns on and to give the Dart test: every month, both halves of the day,
// one- and two-digit days and hours, midnight and noon, a summer-time change, and a whole week.
const SAMPLE_TIMES = [];
for (let m = 0; m < 12; m++) SAMPLE_TIMES.push(new Date(2026, m, m + 1, (m * 5) % 24, (m * 13) % 60).getTime());
for (const [y, mo, d, h, mi] of [[2026, 11, 19, 15, 50], [2027, 0, 15, 0, 0], [2027, 6, 4, 12, 0], [2027, 2, 28, 3, 30],
  [1999, 9, 31, 23, 59], [2041, 4, 9, 9, 5], [2026, 11, 31, 11, 59], [2027, 1, 28, 12, 30]]) {
  SAMPLE_TIMES.push(new Date(y, mo, d, h, mi).getTime());
}
for (let d = 14; d <= 20; d++) SAMPLE_TIMES.push(new Date(2026, 11, d, d - 6, 30).getTime());

const out = { langs: {}, frac: {}, fmt: {}, unknown: {}, dates: {}, rel: {} };
const vectors = { tz: process.env.TZ, node: process.version, numbers: {}, dates: {}, ago: {} };
const INTS = [0, 0.97, 7, 62.5, 999, 1000, 1234, 12345, 123456, 1234567.8, -3];
const ONES = [0, 0.05, 0.09, 0.96, 3.1, 3.15, 9.99, 1234.5, 12345.67, 1234567.89];
const PCTS = [0, 0.004, 0.005, 0.0149, 0.125, 0.455, 0.5, 0.995, 0.999, 1, 0.07, 0.285];
for (const c of C.CURRENCIES) out.frac[c] = new Intl.NumberFormat('en', opts(c)).resolvedOptions().maximumFractionDigits;
for (const lang of LANGS) {
  const locale = I.locale(lang);
  const big = split(locale, 'EUR', 1234567.5);
  const four = new Intl.NumberFormat(locale, opts('EUR')).formatToParts(1234.5).some(p => p.type === 'group');
  // What comes before a negative number (Arabic: a left-to-right mark, then the minus).
  const negParts = new Intl.NumberFormat(locale, { maximumFractionDigits: 2 }).formatToParts(-1);
  const neg = negParts.slice(0, negParts.findIndex(p => p.type === 'integer')).map(p => p.value).join('');
  // Plain numbers group as money does.
  const plain = new Intl.NumberFormat(locale, { maximumFractionDigits: 1 });
  if (plain.format(1234.5) !== (four ? '1' + big.grp + '234' + big.dec + '5' : '1234' + big.dec + '5')
    || plain.format(12345) !== '12' + big.grp + '345') throw new Error('plain numbers differ for ' + lang);
  // The text around a percent ("12 %", "%12", "12‎%‎").
  const pp = new Intl.NumberFormat(locale, { style: 'percent' }).formatToParts(0.12);
  const at = pp.findIndex(p => p.type === 'integer');
  const pctAround = [pp.slice(0, at).map(p => p.value).join(''), pp.slice(at + 1).map(p => p.value).join('')];
  out.langs[lang] = { locale, grp: big.grp, dec: big.dec, minGroup: four ? 1 : 2, neg, pct: pctAround };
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

  // Dates: each pattern, with the month names and the halves of the day it needs.
  out.dates[lang] = {};
  vectors.dates[lang] = {};
  for (const [k, o] of Object.entries(DATES)) {
    const fmt = { pattern: pattern(locale, o) };
    const parts = ms => new Intl.DateTimeFormat(locale, o).formatToParts(ms);
    const field = (ms, type) => parts(ms).find(p => p.type === type).value;
    if (fmt.pattern.includes('MMM')) fmt.months = Array.from({ length: 12 }, (_, m) => field(new Date(2027, m, 3, 9, 7), 'month'));
    // Monday first: 1 to 7 March 2027.
    if (fmt.pattern.includes('EEE')) fmt.weekdays = Array.from({ length: 7 }, (_, i) => field(new Date(2027, 2, 1 + i, 9, 7), 'weekday'));
    if (fmt.pattern.includes('a')) { fmt.am = field(new Date(2027, 2, 3, 9, 7), 'dayPeriod'); fmt.pm = field(new Date(2027, 2, 3, 14, 5), 'dayPeriod'); }
    out.dates[lang][k] = fmt;
    const intl = new Intl.DateTimeFormat(locale, o);
    vectors.dates[lang][k] = SAMPLE_TIMES.map(ms => [ms, intl.format(ms)]);
    for (const ms of SAMPLE_TIMES) {
      if (render(fmt, ms) !== intl.format(ms)) throw new Error(`${lang} ${k}: ${JSON.stringify(render(fmt, ms))} is not ${JSON.stringify(intl.format(ms))} (${JSON.stringify(fmt)})`);
    }
  }
  // How long ago: "now", then each count of minutes, hours and days that ago writes.
  const rtf = new Intl.RelativeTimeFormat(locale, { numeric: 'auto', style: 'short' });
  const counts = (n, unit) => Array.from({ length: n }, (_, i) => rtf.format(-(i + 1), unit));
  out.rel[lang] = { now: rtf.format(0, 'second'), min: counts(59, 'minute'), hr: counts(23, 'hour'), day: counts(6, 'day') };
  vectors.ago[lang] = [...AGO_BACK.map(b => AGO_NOW - b), -1e300].map(at => [at, AGO_NOW, ago(locale, at, AGO_NOW)]);
  vectors.numbers[lang] = {
    fmtInt: INTS.map(n => [n, fmtInt(locale, n)]),
    fmt1: ONES.map(n => [n, fmt1(locale, n)]),
    pct: PCTS.map(n => [n, pct(locale, n)]),
  };
}
const root = path.join(__dirname, '..');
const write = (rel, data) => {
  const file = path.join(root, rel);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, JSON.stringify(data) + '\n');
  console.log('wrote', rel, fs.statSync(file).size, 'bytes');
};
write('assets/i18n/formats.json', out);
write('test/fixtures/format_vectors.json', vectors);
