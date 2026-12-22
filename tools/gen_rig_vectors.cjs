// Draws the web app's exercise figure (rig.js) for every move at fixed times and writes its shapes, so
// the Dart port (lib/core/rig.dart) can be checked shape by shape: test/rig_test.dart.
// Run:  node tools/gen_rig_vectors.cjs
'use strict';
const fs = require('fs');
const path = require('path');
const Rig = require('../app/src/main/assets/www/rig.js');
const C = require('../app/src/main/assets/www/core.js');

// Attributes that hold text: a path's commands, colours, line ends and joins, the dash pattern.
const TEXT = new Set(['d', 'fill', 'stroke', 'stroke-linecap', 'stroke-linejoin', 'stroke-dasharray']);

// One SVG element per shape, in drawing order: {k: tag, ...attributes}.
function shapes(svg) {
  const out = [];
  const el = /<(\w+)\s([^>]*?)\/>/g;
  let m;
  while ((m = el.exec(svg))) {
    const s = { k: m[1] };
    const at = /([\w-]+)="([^"]*)"/g;
    let a;
    while ((a = at.exec(m[2]))) s[a[1]] = TEXT.has(a[1]) ? a[2] : Number(a[2]);
    out.push(s);
  }
  // Everything drawn is an element the parser saw.
  if (svg.replace(el, '') !== '') throw new Error('unparsed SVG: ' + svg.replace(el, '').slice(0, 80));
  return out;
}

const TIMES = [null, 0, 0.33, 0.8, 1.1, 1.6, 2.05, 3.7, 7.95, 15.99];
const vectors = [];
for (const ex of C.EXERCISES) {
  const times = ex === 'box' ? [...TIMES, 4, 8.5, 12, 17] : TIMES;
  for (const t of times) vectors.push({ ex, t, shapes: shapes(Rig.svg(ex, t)) });
}
vectors.push({ ex: 'nope', t: null, shapes: shapes(Rig.svg('nope', null)) });

const file = path.join(__dirname, '..', 'test', 'fixtures', 'rig_vectors.json');
fs.writeFileSync(file, '[\n' + vectors.map(v => JSON.stringify(v)).join(',\n') + '\n]\n');
console.log(`${vectors.length} vectors -> ${path.relative(process.cwd(), file)}`);
