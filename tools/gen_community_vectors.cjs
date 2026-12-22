// Runs the community rules of the web app's core.js on fixed inputs and writes what they return, so the
// Dart port (lib/core/community.dart) can be checked against them: test/community_core_test.dart.
// Run:  node tools/gen_community_vectors.cjs
'use strict';
const fs = require('fs');
const path = require('path');
const C = require('../app/src/main/assets/www/core.js');

const H = 36e5, NOW = 1766400000000; // a fixed "now" (ms) for buildPeople and the story ages
const out = [];
const add = (fn, input, result, extra) => out.push({ fn, in: input, out: JSON.parse(JSON.stringify(result)), ...extra });
const range = (n, f) => Array.from({ length: n }, (_, i) => f(i));

// A doc as the mock in tools/mock.js has it, and odd ones around it.
const good = {
  nick: 'Sami', last: NOW - H, bio: 'Day by day. Running again!', av: 'u2_abc123xyz', since: NOW - 40 * 864e5,
  posts: [
    { id: 'p1', at: NOW - 2 * H, text: 'Day 12 without smoking.', mood: 'proud', day: 12, img: null },
    { id: 'p2', at: NOW - 30 * H, text: 'Any tips for the evening cravings?', mood: 'question' },
  ],
  replies: [{ id: 'r1', to: 'me1:m1', at: NOW - H, text: 'Bravo, keep going!' }],
  hearts: ['me1:m1', 'u3:d1'],
  stories: [{ id: 's1', at: NOW - 3 * H, text: 'First run in 5 years 🏃', bg: 2 }],
  follow: [{ u: 'me1', at: NOW - 5 * H }],
};
const long = (s, n) => s.repeat(Math.ceil(n / s.length)).slice(0, n);
const odd = [
  null, 'str', 42, [], {},
  good,
  { nick: 5, last: '12', bio: null, av: '../x', since: -5, posts: 'x', stories: {}, follow: null, replies: 7, hearts: 'a' },
  { nick: '\u0000 Sa\u202emi \u2066', last: 1.5, bio: ' \ufeff hi \u0085', av: '..', since: 4e12, posts: [], stories: [], follow: [], replies: [], hearts: [] },
  { nick: '  ' + long('Nadia ', 30) + '  ', bio: long('bio 😀 ', 200), av: long('a', 201), since: 3.9e12,
    posts: [{ id: 'x', at: 5, text: long('😀', 700) }, { id: 'y', at: 6, text: '\u0007\u000b\u000c tab\there \n new\u2028line  ' }],
    replies: [{ id: 'r', to: 'u:p', at: 1, text: long('é', 400) }], stories: [{ id: 's', at: 2, text: long('ab ', 250) }] },
  { posts: [
    { id: 'a b', at: 1, text: 'bad id' }, { id: '', at: 1, text: 'empty id' }, { id: long('i', 41), at: 1, text: 'long id' },
    { id: 'ok1', at: '5', text: 'string at' }, { id: 'ok2', at: null, text: 'null at' },
    { id: 'ok3', at: 3, text: '', img: 'u_x1' }, { id: 'ok4', at: 4, text: '  ', img: '' }, { id: 'ok5', at: 5, text: 'x', img: '..' },
    { id: 'ok6', at: 6, text: 'x', mood: 'sad' }, { id: 'ok7', at: 7, text: 'x', day: 12.7 }, { id: 'ok8', at: 8, text: 'x', day: 1e5 },
    { id: 'ok9', at: 9, text: 'x', day: -1 }, { id: 'ok10', at: 10, text: 'x', day: '3' }, { id: 'ok11', at: 11, text: 'x', mood: 'hard', day: 0 },
    null, 'post', { id: 'ok12', at: 12.5, text: 'x', img: 'u.a-b_c', mood: 'tip', day: 99999 },
  ] },
  { posts: range(30, i => ({ id: i < 3 ? 'bad id' : 'p' + i, at: i, text: 't' + i })) },
  { stories: [
    { id: 's1', at: 1, text: 'x', bg: 2.0 }, { id: 's2', at: 2, text: 'x', bg: 6 }, { id: 's3', at: 3, text: 'x', bg: -1 },
    { id: 's4', at: 4, text: 'x', bg: 1.5 }, { id: 's5', at: 5, text: 'x', bg: '2' }, { id: 's6', at: 6, text: '', img: 'u_pic' },
    { id: 's7', at: 7, text: ' ', img: null }, { id: 's8', at: 8, text: 'x', bg: 5 },
  ] },
  { follow: [
    { u: 'a', at: 1 }, { u: 'a', at: 2 }, { u: 'b/c', at: 3 }, { u: '.', at: 4 }, { u: '..', at: 4 }, { u: 'c', at: 'x' },
    { u: 'd' }, null, { u: 'e@x.y+z~1:2', at: 5 }, { u: long('f', 200), at: 6 }, { u: long('g', 201), at: 7 },
  ] },
  { follow: range(505, i => ({ u: 'p' + (i % 503), at: i })) },
  { replies: [
    { id: 'r1', to: 'nocolon', at: 1, text: 'x' }, { id: 'r2', to: 'a:b c', at: 1, text: 'x' }, { id: 'r3', to: 'a:b', at: 1, text: '   ' },
    { id: 'r4', to: ':b', at: 1, text: 'x' }, { id: 'r5', to: 'a:b:c', at: 1, text: 'x' }, { id: 'r6', to: 'a:', at: 1, text: 'x' },
    { id: 'r7', to: 'u.1:p_2', at: 2, text: ' ok ' }, { id: 'r8', to: 'a:b', at: 'x', text: 'x' },
  ] },
  { hearts: ['a:1', 'a:1', 'b', 'c:d', 5, null, 'x:y z', 'e:f', 'c:d', 'g:' + long('h', 41), 'g:' + long('h', 40)] },
  { hearts: range(305, i => 'u:p' + (i % 301)) },
];
for (const d of odd) add('cleanFeed', d, C.cleanFeed(d));

// trimFeed runs on the doc a change made from a cleaned one: newest first, capped; stories older than
// two days (counted from `last`) go.
const trims = [
  { ...C.cleanFeed(good), last: NOW },
  { ...C.cleanFeed(good), last: 0 },
  { ...C.cleanFeed(good), last: NOW, since: 0, av: 'bad/av', nick: ' Sami \u202e', bio: '' },
  { nick: 'n', last: NOW, bio: '', av: '', since: 0,
    posts: range(26, i => ({ id: 'p' + i, at: NOW - (i % 7) * H, text: 't' + i, img: null, mood: null, day: null })),
    stories: [
      { id: 's1', at: NOW - 47 * H, text: 'a', img: null, bg: 0 }, { id: 's2', at: NOW - 48 * H, text: 'b', img: null, bg: 1 },
      { id: 's3', at: NOW - 49 * H, text: 'c', img: null, bg: 2 }, { id: 's4', at: NOW - H, text: 'd', img: null, bg: 3 },
      { id: 's5', at: NOW - H, text: 'e', img: null, bg: 4 },
    ],
    follow: range(502, i => ({ u: 'f' + i, at: i })),
    replies: range(61, i => ({ id: 'r' + i, to: 'a:b', at: i % 5, text: 'r' + i })),
    hearts: range(302, i => 'a:h' + i) },
];
for (const d of trims) add('trimFeed', d, C.trimFeed(JSON.parse(JSON.stringify(d))));

const mods = [
  null, 'x', {}, { hidden: 'x', banned: 5, doctors: [] },
  { hidden: ['a:b', 'bad', 'c:d', 7, 'a:b'], banned: ['u1', 'u/2', '.', 'u3', null], doctors: {
    u3: { name: 'Dr Leila', spec: 'Pulmonology' }, 'a/b': { name: 'X' }, u4: null, u5: { name: '' }, u6: { name: long('N', 90), spec: long('S', 70) },
    u7: { name: ' Dr \u0000Ali ' }, u8: { name: 'Dr K', spec: 5 },
  } },
  { hidden: range(2003, i => 'u:' + i), banned: range(2002, i => 'b' + i), doctors: {} },
];
for (const m of mods) add('cleanMod', m, C.cleanMod(m));

const applies = [
  null, {}, { name: 'Dr A' }, { reg: '123' }, { name: 'Dr A', reg: '123' },
  { name: long('n', 90), spec: long('s', 70), country: long('c', 70), reg: long('r', 50), at: 5 },
  { name: ' \u202eDr B ', spec: 'GP', country: 'TN', reg: ' 77 ', at: 'x' }, { name: '  ', reg: '1' },
];
for (const a of applies) add('cleanApply', a, C.cleanApply(a));

const reports = [null, {}, { keys: 'x' }, { keys: ['a:b', 'a:b', 'bad', 'c:d', 4] }, { keys: range(60, i => 'u:p' + (i % 55)), at: 1 }];
for (const r of reports) add('cleanReport', r, C.cleanReport(r));

const X = 'f83OJ3D2xF1Bg8vub9tLe1gHMzV76e8Tus9uPHvRVEU', Y = 'x_FEzRu9m36HLN_tue659LNpXW6pCyStikYjKIWI5a0';
const dms = [
  null, 'x', {}, { pub: { kty: 'EC', crv: 'P-256', x: X, y: Y, d: 'secret', ext: true, key_ops: [] }, out: [] },
  { pub: { kty: 'EC', crv: 'P-384', x: X, y: Y } }, { pub: { kty: 'RSA', crv: 'P-256', x: X, y: Y } },
  { pub: { kty: 'EC', crv: 'P-256', x: long('A', 65), y: Y } }, { pub: { kty: 'EC', crv: 'P-256', x: 'a.b', y: Y } },
  { pub: { kty: 'EC', crv: 'P-256', x: X } }, { pub: 'x' },
  { pub: null, out: [
    { id: 'm1', to: 'u2', at: 1, iv: 'AAAAAAAAAAAAAAAA', ct: 'abc=' }, { id: 'm 2', to: 'u2', at: 1, iv: 'AAAA', ct: 'abc' },
    { id: 'm3', to: 'u/2', at: 1, iv: 'AAAA', ct: 'abc' }, { id: 'm4', to: 'u2', at: '1', iv: 'AAAA', ct: 'abc' },
    { id: 'm5', to: 'u2', at: 1, iv: long('A', 25), ct: 'abc' }, { id: 'm6', to: 'u2', at: 1, iv: 'AAAA', ct: long('B', 1401) },
    { id: 'm7', to: 'u2', at: 1, iv: 'AA AA', ct: 'abc' }, { id: 'm8', to: 'u2', at: 2, iv: long('A', 24), ct: long('B', 1400), extra: 1 },
    null, { id: 'm9', to: 'u2', at: 3, iv: '', ct: 'abc' },
  ] },
  { out: range(205, i => ({ id: 'm' + i, to: i < 4 ? 'bad/id' : 'u2', at: i, iv: 'AAAA', ct: 'BBBB' })) },
];
for (const d of dms) add('cleanDm', d, C.cleanDm(d));

const trimDms = [
  { pub: null, out: [] },
  { pub: { kty: 'EC', crv: 'P-256', x: X, y: Y }, out: [{ id: 'b', to: 'u', at: 2, iv: 'A', ct: 'B' }, { id: 'a', to: 'u', at: 1, iv: 'A', ct: 'B' }, { id: 'c', to: 'u', at: 2, iv: 'A', ct: 'C' }] },
  { pub: null, out: range(203, i => ({ id: 'm' + i, to: 'u', at: (i * 7) % 11, iv: 'A', ct: 'B' })) },
];
for (const d of trimDms) add('trimDm', d, C.trimDm(JSON.parse(JSON.stringify(d))));

// The feed and the people from several docs: banned people and hidden items left out, doctors named.
const docs = {
  u2: good,
  u3: { nick: 'drleila', last: NOW - 3 * H, bio: 'Pulmonologist', posts: [{ id: 'd1', at: NOW - 5 * H, text: 'Cravings fade.', mood: 'tip' }],
    replies: [{ id: 'r2', to: 'u2:p2', at: NOW - 20 * H, text: 'Walk.' }, { id: 'r3', to: 'u2:p2', at: NOW - 19 * H, text: 'Teeth.' }, { id: 'r4', to: 'u2:p2', at: NOW - 18 * H, text: 'Gum.' }],
    hearts: ['u2:p1'], stories: [{ id: 'old', at: NOW - 25 * H, text: 'old story' }, { id: 'hid', at: NOW - 2 * H, text: 'hidden story' }], follow: [{ u: 'bad1', at: 1 }, { u: 'u2', at: 2 }] },
  me1: { nick: 'Yassine', last: NOW - 4 * H, posts: [{ id: 'm1', at: NOW - 4 * H, text: 'Starting today.' }, { id: 'm2', at: NOW - 4 * H, text: 'Same time.' }],
    hearts: ['u2:p1', 'u3:d1'], follow: [{ u: 'u2', at: NOW - 6 * H }], replies: [{ id: 'x1', to: 'u3:d1', at: NOW - 2 * H, text: 'Thanks' }],
    stories: [{ id: 'n2', at: NOW - 2 * H, text: 'two', bg: 1 }, { id: 'n1', at: NOW - 3 * H, text: 'one', bg: 0 }] },
  bad1: { nick: 'Spam', posts: [{ id: 'z', at: NOW, text: 'spam' }], hearts: ['u2:p1'] },
  'a/b': { nick: 'Bad id', posts: [{ id: 'q', at: NOW, text: 'x' }] },
  u5: { nick: 'Quiet', posts: [{ id: 'h1', at: NOW - H, text: 'hidden post' }], replies: [{ id: 'h2', to: 'u2:p1', at: NOW, text: 'hidden reply' }] },
  u6: 'not a doc',
};
const mod = { hidden: ['u5:h1', 'u5:h2', 'u3:hid'], banned: ['bad1'], doctors: { u3: { name: 'Dr Leila', spec: 'Pulmonology' } } };
add('buildFeed', { docs, mod }, C.buildFeed(docs, mod));
add('buildFeed', { docs: {}, mod: null }, C.buildFeed({}, null));
add('buildPeople', { docs, mod, now: NOW }, C.buildPeople(docs, mod, NOW));
add('buildPeople', { docs: { u2: good }, mod: null, now: NOW + 30 * H }, C.buildPeople({ u2: good }, null, NOW + 30 * H));

// data.js hashN (avatar colours, post backgrounds)
const hashN = s => { let h = 0; for (const ch of String(s)) h = (h * 31 + ch.codePointAt(0)) >>> 0; return h; };
for (const s of ['', 'u2', 'me1', 'u2:p1', '💙x', 'a'.repeat(50), 'XyZ:12345']) add('hashN', s, hashN(s));

const file = path.join(__dirname, '..', 'test', 'fixtures', 'community_vectors.json');
fs.writeFileSync(file, JSON.stringify(out, null, 0) + '\n');
console.log('wrote', out.length, 'vectors,', fs.statSync(file).size, 'bytes');
