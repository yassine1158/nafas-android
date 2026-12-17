// Writes test/fixtures/state_vectors.json: stored 'nafas.v1' texts and, for each, the exact text
// the web app would write back on its next save (store.js loadState, then JSON.stringify).
// test/app_store_test.dart checks the Flutter app loads and saves them the same way.
'use strict';
const fs = require('fs');
const path = require('path');
const C = require('../app/src/main/assets/www/core.js');

// store.js loadState, then save().
function nextSave(text) {
  let raw;
  try { raw = JSON.parse(text); } catch (e) { raw = null; }
  if (!raw || typeof raw !== 'object') return JSON.stringify({ profile: null, events: [] });
  const profile = raw.profile && !C.validateProfile(raw.profile).length ? C.cleanProfile(raw.profile) : null;
  const events = Array.isArray(raw.events) ? raw.events.map(C.cleanEvent).filter(Boolean) : [];
  return JSON.stringify({ profile, events });
}

const day = Date.UTC(2026, 0, 10, 7, 30);
const profile = {
  quitAt: day, perDay: 20, perPack: 20, packPrice: 12.5, currency: 'EUR', lang: 'aeb',
  reasons: ['صحتي', 'My kids 👧👦', 'Quote " and \\ backslash', 'Line\nbreak\ttab', 'Lone \ud800 half'],
  updatedAt: day + 1000, seen: ['m20', 'h12', 'd1'], goal: { name: 'Vélo 🚲', price: 300 },
};
const events = [
  { id: 'e1', type: 'craving', at: day + 3600e3, trigger: 'coffee' },
  { id: 'e2', type: 'slip', at: day + 7200e3, count: 2, trigger: 'stress' },
  { id: 'e3', type: 'pledge', at: day + 86400e3 },
  { id: 'e4', type: 'move', at: day + 90000e3, kind: 'lungs' },
  { id: 'e5', type: 'restart', at: day + 100000e3 },
  { id: 'e6', type: 'craving', at: day + 110000e3 },
];
const cases = {
  // As the current web app saves it: comes back unchanged.
  saved: JSON.stringify({ profile, events }),
  // Fractions and tiny prices, as JSON writes them.
  numbers: JSON.stringify({ profile: { ...profile, perDay: 7.5, perPack: 25, packPrice: 0.1 + 0.2, goal: { name: 'x', price: 1e-7 } }, events: [] }),
  // Written by an older version: no lang, no seen, no goal, unknown fields, bad events.
  older: JSON.stringify({
    profile: { quitAt: day, perDay: 10, perPack: 20, packPrice: 9, currency: 'TND', reasons: ['a'], updatedAt: day, theme: 'dark' },
    events: [{ id: 'a', type: 'slip', at: day + 5 }, { id: 'b', type: 'nope', at: day }, null, 'x', { id: 'c', type: 'craving', at: 'soon' },
      { id: 'd', type: 'move', at: day + 9, kind: 'flying' }, { id: 'e'.repeat(50), type: 'slip', at: day + 10, count: 900, trigger: 'boredom' }],
    version: 0,
  }),
  // A profile that no longer passes the checks: it is dropped, the events stay.
  badProfile: JSON.stringify({ profile: { ...profile, perDay: 0 }, events }),
  // Not a state at all.
  notJson: '{"profile": ',
  array: '[1,2,3]',
  nul: 'null',
};
const out = Object.entries(cases).map(([name, text]) => ({ name, text, next: nextSave(text) }));
const file = path.join(__dirname, '..', 'test', 'fixtures', 'state_vectors.json');
fs.writeFileSync(file, JSON.stringify(out, null, 1) + '\n');
console.log('wrote', path.relative(process.cwd(), file), out.length, 'states');
