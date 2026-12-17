// Runs the web app's core.js on fixed inputs and writes what it returns, so the Dart port
// (lib/core/core.dart) can be checked against it: test/core_test.dart.
// Run with the same time zone as the Dart tests:  TZ=Europe/Paris node tools/gen_core_vectors.cjs
'use strict';
const fs = require('fs');
const path = require('path');
const C = require('../app/src/main/assets/www/core.js');

const TZ = process.env.TZ;
if (TZ !== 'Europe/Paris') { console.error('Run with TZ=Europe/Paris'); process.exit(1); }

// Dates become milliseconds and NaN a string, so everything fits in JSON.
const plain = v => JSON.parse(JSON.stringify(v, (k, x) => {
  if (typeof x === 'number' && Number.isNaN(x)) return 'NaN';
  return x;
}), (k, x) => x);
const ms = d => (d instanceof Date ? d.getTime() : d);
const at = (y, mo, d, h = 12, mi = 0) => new Date(y, mo - 1, d, h, mi).getTime(); // local time

const P1 = { quitAt: at(2026, 1, 10, 8, 30), perDay: 20, perPack: 20, packPrice: 12.5, currency: 'EUR', lang: 'fr', reasons: ['health', 'kids'], updatedAt: at(2026, 1, 10), seen: ['m20'], goal: { name: 'Bike', price: 300 } };
const P2 = { quitAt: at(2026, 4, 2, 9, 0), perDay: 7.5, perPack: 25, packPrice: 9, currency: 'TND', reasons: [], updatedAt: at(2026, 3, 1), seen: [], goal: null };
const P3 = { quitAt: at(2015, 5, 1, 23, 50), perDay: 40, perPack: 20, packPrice: 1500, currency: 'JPY', reasons: [], updatedAt: at(2015, 5, 1), seen: [], goal: { name: 'Trip', price: 900000 } };
const PROFILES = [P1, P2, P3];

const RAW_EVENTS = [
  { id: 'e1', type: 'craving', at: at(2026, 1, 11, 9, 15), trigger: 'coffee' },
  { id: 'e2', type: 'craving', at: at(2026, 1, 11, 22, 5), trigger: 'stress' },
  { id: 'e3', type: 'slip', at: at(2026, 1, 20, 13, 0), count: 3, trigger: 'friends' },
  { id: 'e4', type: 'slip', at: at(2026, 3, 29, 1, 30) },
  { id: 'e5', type: 'craving', at: at(2026, 3, 29, 3, 30), trigger: 'morning' },
  { id: 'e6', type: 'pledge', at: at(2026, 3, 27, 8, 0) },
  { id: 'e7', type: 'pledge', at: at(2026, 3, 28, 8, 0) },
  { id: 'e8', type: 'pledge', at: at(2026, 3, 29, 8, 0) },
  { id: 'e9', type: 'move', at: at(2026, 3, 29, 18, 0), kind: 'lungs' },
  { id: 'e10', type: 'craving', at: at(2026, 10, 25, 2, 30), trigger: 'alcohol' },
  { id: 'e11', type: 'slip', at: at(2026, 10, 25, 23, 59), count: 2, trigger: 'alcohol' },
  { id: 'e12', type: 'craving', at: at(2025, 12, 31, 23, 0), trigger: 'bored' }, // before P1 quit
  { id: 'e13', type: 'restart', at: at(2026, 2, 1, 10, 0) },
  { id: 'e14', type: 'pledge', at: at(2026, 10, 24, 7, 0) },
  { id: 'e15', type: 'pledge', at: at(2026, 10, 25, 7, 0) },
  { id: 'e16', type: 'craving', at: at(2026, 4, 3, 0, 0), trigger: 'meal' },
  { id: 'e17', type: 'slip', at: at(2026, 4, 5, 16, 45), count: 1, trigger: 'driving' },
];
const EVENTS = RAW_EVENTS.map(C.cleanEvent).filter(Boolean);
const NOWS = [
  at(2026, 1, 10, 8, 29), at(2026, 1, 10, 8, 50), at(2026, 1, 11, 12, 0), at(2026, 3, 29, 1, 59), at(2026, 3, 29, 3, 1),
  at(2026, 3, 30, 0, 0), at(2026, 4, 2, 8, 0), at(2026, 4, 6, 9, 0), at(2026, 10, 25, 2, 30), at(2026, 10, 25, 3, 30),
  at(2026, 10, 26, 0, 30), at(2026, 12, 17, 9, 0), at(2027, 1, 10, 8, 30),
];

const out = { tz: TZ, offsets: [at(2026, 1, 15), at(2026, 7, 15)].map(t => -new Date(t).getTimezoneOffset()), cases: {} };
const add = (name, args, value) => (out.cases[name] = out.cases[name] || []).push({ args: plain(args), out: plain(value) });

for (const p of PROFILES) for (const now of NOWS) {
  const s = C.computeStats(p, EVENTS, now);
  add('computeStats', [p, EVENTS, now], s);
  add('badges', [s], C.badges(s));
  add('unlocked', [s], C.unlocked(s));
  add('lifeMin', [s], C.lifeMin(s));
  if (p.goal) { const g = C.goalStatus(p.goal, s, p, now); add('goalStatus', [p.goal, s, p, now], g); }
}
for (const p of PROFILES) for (const now of [NOWS[4], NOWS[7], NOWS[9], NOWS[11]]) for (const weeks of [12, 6]) {
  add('calendar', [p, EVENTS, now, weeks], C.calendar(p, EVENTS, now, weeks).map(w => w.map(d => ({ ...d, date: ms(d.date) }))));
}
const ELAPSED = [0, 60e3, 20 * 60e3 - 1, 20 * 60e3, 3600e3, 720 * 60e3, 2 * 864e5, 3.5 * 864e5, 30 * 864e5, 100 * 864e5, 365 * 864e5, 400 * 864e5, 3000 * 864e5, 6000 * 864e5];
for (const e of ELAPSED) {
  add('recovery', [e], C.recovery(e));
  add('milestones', [e], C.milestones(e));
  add('nextMilestone', [e], C.nextMilestone(e));
}
for (const now of NOWS) for (const days of [14, 7]) add('dailySeries', [EVENTS, now, days], C.dailySeries(EVENTS, now, days).map(r => ({ ...r, date: ms(r.date) })));
for (const now of NOWS) add('pledgeStreak', [EVENTS, now], C.pledgeStreak(EVENTS, now));
for (const p of PROFILES) { add('triggerStats', [EVENTS, p.quitAt], C.triggerStats(EVENTS, p.quitAt)); add('hourStats', [EVENTS, p.quitAt], C.hourStats(EVENTS, p.quitAt)); }
for (const n of [1, 7.5, 20, 40]) add('lifeLostDays', [n], C.lifeLostDays(n));
for (const id of ['craving', 'lungs', 'anywhere', 'morning', 'nope']) add('routineSec', [id], C.routineSec(id));
for (const t of [...NOWS, at(2026, 3, 29, 0, 0), at(2026, 3, 28, 23, 59), at(2026, 10, 25, 0, 0), at(2026, 10, 24, 23, 59), Date.UTC(2026, 5, 30, 22, 30)]) add('dayKey', [t], C.dayKey(t));

const LANGS = [['ar-TN'], ['aeb'], ['aeb-Latn'], ['ar'], ['ar-EG'], ['fr-FR'], ['fr'], ['en-US'], ['EN-gb'], ['de-AT'], ['pt-BR'], ['tr'], ['it-CH'], ['es-419'], ['zz'], [], ['ru', 'fr'], ['ru', 'xx', 'es-MX'], ['frr'], ['english']];
for (const l of LANGS) add('detectLang', [l], C.detectLang(l));
const CURL = [['fr-TN'], ['ar-TN'], ['de-DE'], ['de-AT'], ['en-US'], ['en'], ['pt-BR'], ['ar-SA'], ['es-419'], ['zh-Hans-CN'], ['sr-Latn-RS'], ['en_GB'], [], ['fr', 'ar-MA'], ['en-XK'], ['fr-ZZ', 'ar-DZ']];
for (const l of CURL) add('guessCurrency', [l], C.guessCurrency(l));
const NUMS = ['7,5', '7.500', '1 200', '', 'abc', '-3', '12.', 5, 0, '1.234,5', '1,234.5', ' 12 ', "1'000", '١٢', null, '.5', '-.5', '5e3', '--5', '12.34.56', '1 200,75', '0,0', '-0', '3.', '.', '-'];
for (const v of NUMS) add('parseNum', [v], C.parseNum(v));

const VP = [P1, P2, P3, { ...P1, quitAt: '2026' }, { ...P1, perDay: 0 }, { ...P1, perDay: 201 }, { ...P1, perDay: 200 }, { ...P1, perPack: 101 },
  { ...P1, packPrice: -1 }, { ...P1, packPrice: 1e6 + 1 }, { ...P1, packPrice: 0 }, { ...P1, currency: 'eur' }, { ...P1, currency: 'EURO' }, null, {}, { ...P1, perDay: '20' }];
for (const p of VP) add('validateProfile', [p], C.validateProfile(p));
const CP = [P1, P2, P3,
  { ...P1, lang: 'xx', junk: 1, reasons: ['a', 3, 'x'.repeat(250), ...Array.from({ length: 25 }, (_, i) => 'r' + i)], seen: ['m20', 'toolong123', 5, 'd1'] },
  { ...P1, lang: 'aeb-latn', goal: { name: '  New phone  ', price: 1e9 } },
  { ...P1, goal: { name: '   ', price: 10 } }, { ...P1, goal: { name: 'x', price: 0 } }, { ...P1, goal: { name: 'x', price: 1e9 + 1 } },
  { ...P1, goal: { name: 'y'.repeat(80), price: 5 } }, { ...P1, reasons: 'no', seen: null, goal: undefined }];
for (const p of CP) add('cleanProfile', [p], C.cleanProfile(p));
const CE = [...RAW_EVENTS, { id: 'c1', type: 'craving', at: 5, trigger: 'nope' }, { id: 'c2', type: 'slip', at: 5, count: 3.6 }, { id: 'c3', type: 'slip', at: 5, count: 0 },
  { id: 'c4', type: 'slip', at: 5, count: 201 }, { id: 'c5', type: 'slip', at: 5, count: '3' }, { id: 'c6', type: 'move', at: 5, kind: 'fly' }, { id: 'c7', type: 'pledge', at: 5, trigger: 'coffee' },
  { id: 'x'.repeat(50), type: 'restart', at: 5 }, { id: 7, type: 'craving', at: 5 }, { id: 'c9', type: 'party', at: 5 }, { id: 'c10', type: 'craving', at: '5' }, null, 'event',
  { id: 'c11', type: 'slip', at: 5, count: 200, trigger: 'coffee' }, { id: 'c12', type: 'slip', at: 5, count: 1.4 }];
for (const e of CE) add('cleanEvent', [e], C.cleanEvent(e));
const IMP = [JSON.stringify({ profile: P1, events: RAW_EVENTS }), JSON.stringify({ profile: P2, events: [] }), '{oops', JSON.stringify({ profile: { ...P1, perDay: 0 }, events: [] }),
  JSON.stringify({ profile: P1, events: {} }), JSON.stringify({ profile: P1 }), JSON.stringify(null), JSON.stringify([1]), JSON.stringify({ profile: P3, events: [null, { id: 'z', type: 'slip', at: 9 }], extra: true })];
for (const s of IMP) add('parseImport', [s], C.parseImport(s));

const file = path.join(__dirname, '..', 'test', 'fixtures', 'core_vectors.json');
fs.mkdirSync(path.dirname(file), { recursive: true });
fs.writeFileSync(file, JSON.stringify(out) + '\n');
console.log('wrote', path.relative(process.cwd(), file), Object.entries(out.cases).map(([k, v]) => k + ':' + v.length).join(' '));

// Money as the web app wrote it (core.formatMoney with the language's locale).
{
  const I = require('../app/src/main/assets/www/i18n.js');
  const v = JSON.parse(fs.readFileSync(file, 'utf8'));
  v.cases.formatMoney = [];
  for (const lang of C.LANGS) for (const c of ['EUR', 'USD', 'TND', 'JPY', 'MAD', 'TRY', 'BRL', 'SAR', 'KWD', 'GBP', 'DZD', 'CLP', 'XYZ', 'eur', 'EURO']) {
    // Also: a negative amount, amounts written with an exponent (1.45e-7, 1e21), a half cent.
    for (const n of [0, 0.5, 1.005, 12.5, 999.999, 1234.5, 99999.995, 1234567.891, -12.5, 1.45e-7, 0.005, 1e21, 123456789012.345]) {
      v.cases.formatMoney.push({ args: [n, c, lang], out: C.formatMoney(n, c, I.locale(lang)) });
    }
  }
  fs.writeFileSync(file, JSON.stringify(v) + '\n');
  console.log('formatMoney:' + v.cases.formatMoney.length);
}
