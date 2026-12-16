/* Games page: save your lungs, and the two quizzes. */
/* games */
const shuffle = a => { a = a.slice(); for (let i = a.length - 1; i > 0; i--) { const j = Math.floor(Math.random() * (i + 1)); [a[i], a[j]] = [a[j], a[i]]; } return a; };
const cap = s => s.charAt(0).toLocaleUpperCase(loc()) + s.slice(1);
const gm = { id: null, cover: 'intro' };
function openGame(id) {
  gm.id = id;
  $('#game').hidden = false; $('#game').scrollTop = 0;
  lockScroll(true);
  renderGameHead();
  if (id === 'crush') crushCover('intro'); else quizStart(id);
}
function renderGameHead() { $('#gmT').textContent = t('g.' + gm.id); $('#gmS').textContent = t('g.' + gm.id + '.d'); }
function closeGame() {
  crushStop(); clearInterval(qz.tick);
  gm.id = null;
  $('#game').hidden = true;
  $('#gmBody').innerHTML = '';
  lockScroll(false);
  renderAll();
}

/* "Save your lungs": tap the falling cigarettes before they reach the lungs.
   A pack takes 3 taps, a water drop that gets through gives a heart back,
   quick hits in a row build a combo, and every 15 points is a new level. */
const HEART = '<svg viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M12 21C6 16.6 2.5 13.2 2.5 9.1 2.5 6.3 4.7 4 7.4 4c1.9 0 3.6 1 4.6 2.7C13 5 14.7 4 16.6 4c2.7 0 4.9 2.3 4.9 5.1 0 4.1-3.5 7.5-9.5 11.9z"/></svg>';
const P2 = d => (typeof Path2D === 'function' ? new Path2D(d) : null);
const LOBE_D = ['M92 64C88 50 80 44 70 46 44 52 22 88 18 128 15 158 30 178 56 177 78 176 92 162 93 138Z', 'M108 64C112 50 120 44 130 46 156 52 178 88 182 128 185 158 170 178 144 177 122 176 108 162 107 138Z'];
const LOBES = LOBE_D.map(P2).filter(Boolean), LUNGS = P2(LOBE_D.join(''));
const BRONCHI = P2('M100 54C97 64 88 74 72 84M100 54C103 64 112 74 128 84M72 84C63 91 55 103 49 117M72 84C68 99 66 115 66 133M72 84C79 97 83 111 85 127M49 117C43 126 39 138 37 150M49 117C51 130 53 144 55 158M66 133C62 145 62 157 64 167M128 84C137 91 145 103 151 117M128 84C132 99 134 115 134 133M128 84C121 97 117 111 115 127M151 117C157 126 161 138 163 150M151 117C149 130 147 144 145 158M134 133C138 145 138 157 136 167');
const CR_LV = 15;
const cr = { run: false, raf: 0, items: [], parts: [], texts: [], spots: [], dust: [], score: 0, crushed: 0, hearts: 3, el: 0, spawn: 0, w: 0, h: 0, dpr: 1, ctx: null, last: 0, hit: 0, shake: 0, combo: 0, comboT: 0, lvl: 1, banner: 0, best0: 0 };
const mixC = (a, b, f) => { const pa = [1, 3, 5].map(i => parseInt(a.slice(i, i + 2), 16)), pb = [1, 3, 5].map(i => parseInt(b.slice(i, i + 2), 16)); return 'rgb(' + pa.map((v, i) => Math.round(v + (pb[i] - v) * f)).join(',') + ')'; };
const rnd = (a, b) => a + Math.random() * (b - a);
function crushCover(kind) {
  gm.cover = kind;
  const b = bests().crush, rec = kind === 'end' && cr.score > 0 && cr.score > cr.best0;
  const body = kind === 'intro'
    ? `<h2>${esc(t('g.crush'))}</h2><p>${esc(t('g.crush.how'))}</p>${b != null ? `<p class="gmBest">${esc(t('g.best', { n: fmtInt(b) }))}</p>` : ''}<button class="btn" type="button" data-gm="start">${esc(t('g.play'))}</button>`
    : `<p class="gmBig">${esc(fmtInt(cr.score))}</p>${rec ? `<p class="gmRec">${esc(t('g.record'))}</p>` : ''}<h2>${esc(t('g.over'))}</h2><p>${esc(t('g.crush.end', { n: fmtInt(cr.crushed) }))}</p><p class="gmBest">${esc(t('g.reached', { n: fmtInt(cr.lvl) }))}<br>${esc(t('g.best', { n: fmtInt(b || 0) }))}</p><div class="btns"><button class="btn" type="button" data-gm="start">${esc(t('g.again'))}</button><button class="btn ghost" type="button" data-gm="close">${esc(t('sos.close'))}</button></div>`;
  $('#gmBody').innerHTML = `<div class="gmStage" id="gmStage"><canvas id="gmCv" role="img" aria-label="${esc(t('g.crush.d'))}"></canvas><div class="gmHud" id="gmHud" hidden></div><div class="gmCover${kind === 'end' ? ' end' : ''}">${body}</div></div>`;
  crushSize(); crushDraw();
  $('#gmBody [data-gm=start]').focus({ preventScroll: true });
}
function crushSize() {
  const cv = $('#gmCv');
  if (!cv) return;
  const r = cv.getBoundingClientRect();
  cr.dpr = Math.min(2, window.devicePixelRatio || 1);
  cr.w = r.width; cr.h = r.height;
  cv.width = Math.max(1, Math.round(r.width * cr.dpr)); cv.height = Math.max(1, Math.round(r.height * cr.dpr));
  cr.ctx = cv.getContext('2d');
  if (!cr.dust.length) for (let k = 0; k < 22; k++) cr.dust.push({ x: Math.random(), y: Math.random(), r: rnd(0.6, 2), v: rnd(0.01, 0.04) });
}
function crushHud() {
  const hud = $('#gmHud');
  if (hud) hud.innerHTML = `<span class="hSc">${esc(fmtInt(cr.score))}</span><span class="hLv">${esc(t('g.level', { n: fmtInt(cr.lvl) }))}</span><span class="hts">${[0, 1, 2].map(k => `<span class="${k < cr.hearts ? '' : 'off'}">${HEART}</span>`).join('')}</span>`;
}
function crushStart() {
  const cover = $('#gmBody .gmCover');
  if (cover) cover.remove();
  Object.assign(cr, { run: true, items: [], parts: [], texts: [], spots: [], score: 0, crushed: 0, hearts: 3, el: 0, spawn: 0.4, hit: 0, shake: 0, combo: 0, comboT: 0, lvl: 1, banner: 1.4, best0: bests().crush || 0, last: performance.now() });
  crushSize(); crushHud();
  $('#gmHud').hidden = false;
  cancelAnimationFrame(cr.raf);
  cr.raf = requestAnimationFrame(crushFrame);
}
function crushStop() { cr.run = false; cancelAnimationFrame(cr.raf); }
const lungBox = () => { const s = Math.min(cr.w * 0.84, cr.h * 0.42, 400) / 200; return { s, x: (cr.w - 200 * s) / 2, y: cr.h - 184 * s - 10 }; };
const cigLen = () => Math.max(64, Math.min(104, cr.w * 0.19));
function burst(x, y, color, n, smoke, speed = 240) {
  for (let k = 0; k < n; k++) cr.parts.push({ x, y, vx: (Math.random() - 0.5) * speed, vy: smoke ? -30 - Math.random() * 50 : -Math.random() * speed, life: 0.45 + Math.random() * 0.5, color, smoke, s: smoke ? 5 + Math.random() * 8 : 2 + Math.random() * 3.5 });
}
const floatText = (x, y, text, color, big) => cr.texts.push({ x, y, text, color, big, life: 1 });
// tar that sticks to the lungs each time smoke gets in
function addTar() {
  const c = cr.ctx;
  if (!c || !LOBES.length) return;
  c.save(); c.setTransform(1, 0, 0, 1, 0, 0);
  for (let n = 0, tries = 0; n < 7 && tries < 80; tries++) {
    const x = rnd(20, 180), y = rnd(50, 176);
    if (LOBES.some(p => c.isPointInPath(p, x, y))) { cr.spots.push({ x, y, r: rnd(3, 9), a: rnd(0.35, 0.75) }); n++; }
  }
  c.restore();
}
function spawnItem() {
  const L = cigLen(), lv = cr.lvl, roll = Math.random();
  const kind = roll < 0.12 ? 'drop' : lv >= 2 && roll < 0.24 ? 'pack' : 'cig';
  const base = cr.h * Math.min(0.5, 0.15 + 0.045 * (lv - 1)) * rnd(0.85, 1.15);
  const it = { kind, x: cr.w * rnd(0.12, 0.88), y: -L * 0.6, v: kind === 'drop' ? cr.h * 0.2 : kind === 'pack' ? base * 0.62 : base, r: kind === 'cig' ? rnd(-0.7, 0.7) : rnd(-0.15, 0.15), vr: kind === 'cig' ? rnd(-0.8, 0.8) : 0, L, hp: kind === 'pack' ? 3 : 1, wob: 0 };
  cr.items.push(it);
  cr.spawn = Math.max(0.36, 1.1 - 0.08 * (lv - 1)) * rnd(0.7, 1.3);
}
function crushFrame(now) {
  if (!cr.run) return;
  let dt = Math.min(0.05, (now - cr.last) / 1000);
  cr.last = now;
  if (document.hidden) dt = 0;
  cr.el += dt; cr.spawn -= dt;
  if (cr.spawn <= 0) spawnItem();
  const lb = lungBox(), floor = lb.y + 58 * lb.s;
  let hud = false;
  for (const it of cr.items) {
    it.y += it.v * dt; it.r += it.vr * dt; it.wob = Math.max(0, it.wob - dt * 3);
    if (it.kind === 'cig' && Math.random() < dt * 6) { const a = it.L / 2 + it.L * 0.06; cr.parts.push({ x: it.x - Math.cos(it.r) * a, y: it.y - Math.sin(it.r) * a, vx: rnd(-8, 8), vy: -26, life: 0.8, color: '#c9d6d3', smoke: true, s: 3 + Math.random() * 4 }); }
    if (it.y < floor) continue;
    it.gone = true; hud = true;
    if (it.kind === 'drop') { if (cr.hearts < 3) cr.hearts++; burst(it.x, floor, '#8fd8ff', 14); floatText(it.x, floor - 20, '+♥', '#8fd8ff'); }
    else { cr.hearts--; cr.hit = 1; cr.shake = 0.35; cr.combo = 0; buzz(70); burst(it.x, floor, '#7d8583', 18, true); addTar(); }
  }
  cr.items = cr.items.filter(i => !i.gone);
  for (const p of cr.parts) { p.x += p.vx * dt; p.y += p.vy * dt; p.vy += (p.smoke ? -20 : 360) * dt; p.life -= dt; }
  cr.parts = cr.parts.filter(p => p.life > 0);
  for (const x of cr.texts) { x.y -= 46 * dt; x.life -= dt * 0.9; }
  cr.texts = cr.texts.filter(x => x.life > 0);
  cr.hit = Math.max(0, cr.hit - dt * 2); cr.shake = Math.max(0, cr.shake - dt); cr.banner = Math.max(0, cr.banner - dt);
  cr.comboT = Math.max(0, cr.comboT - dt);
  if (!cr.comboT) cr.combo = 0;
  for (const d of cr.dust) { d.y -= d.v * dt; if (d.y < 0) { d.y = 1; d.x = Math.random(); } }
  if (hud) crushHud();
  crushDraw();
  if (cr.hearts <= 0) { crushStop(); setBest('crush', cr.score); buzz([40, 80, 40]); crushCover('end'); return; }
  cr.raf = requestAnimationFrame(crushFrame);
}
function drawLungs(c, lb) {
  const dmg = 1 - Math.max(0, cr.hearts) / 3, breath = 1 + 0.025 * Math.sin(cr.el * 2 * Math.PI / 3.6);
  c.save();
  c.translate(lb.x + 100 * lb.s, lb.y + 120 * lb.s); c.scale(lb.s * breath, lb.s * breath); c.translate(-100, -120);
  // soft glow behind
  const g0 = c.createRadialGradient(100, 120, 10, 100, 120, 130);
  g0.addColorStop(0, `rgba(127,227,200,${(0.22 * (1 - dmg)).toFixed(2)})`); g0.addColorStop(1, 'rgba(127,227,200,0)');
  c.fillStyle = g0; c.fillRect(-40, -20, 280, 240);
  // trachea with its rings
  c.fillStyle = mixC('#f1d9d4', '#9c9490', dmg); c.beginPath(); c.roundRect ? c.roundRect(93, 0, 14, 60, 6) : c.rect(93, 0, 14, 60); c.fill();
  c.strokeStyle = 'rgba(120,70,70,.35)'; c.lineWidth = 1.6;
  for (let y = 6; y < 56; y += 7) { c.beginPath(); c.moveTo(94, y); c.quadraticCurveTo(100, y + 2.5, 106, y); c.stroke(); }
  LOBES.forEach((p, k) => {
    const cx = k ? 140 : 60, g = c.createRadialGradient(cx - (k ? -6 : 6), 100, 8, cx, 120, 90);
    g.addColorStop(0, mixC('#ffc9d4', '#8c8380', dmg)); g.addColorStop(0.55, mixC('#f2899f', '#5f5755', dmg)); g.addColorStop(1, mixC('#c9566f', '#3a3433', dmg));
    c.fillStyle = g; c.fill(p);
  });
  c.save();
  if (LUNGS) c.clip(LUNGS);
  for (const s of cr.spots) { c.fillStyle = `rgba(28,22,20,${s.a})`; c.beginPath(); c.arc(s.x, s.y, s.r, 0, 7); c.fill(); }
  if (BRONCHI) { c.strokeStyle = mixC('#ffe1e7', '#a39a97', dmg); c.globalAlpha = 0.55; c.lineWidth = 3.2; c.lineCap = 'round'; c.stroke(BRONCHI); c.globalAlpha = 1; }
  // highlight on the upper outer side of each lobe
  c.fillStyle = 'rgba(255,255,255,.16)';
  c.beginPath(); c.ellipse(44, 100, 12, 30, 0.35, 0, 7); c.fill();
  c.beginPath(); c.ellipse(156, 100, 12, 30, -0.35, 0, 7); c.fill();
  c.restore();
  if (cr.hit > 0) { c.fillStyle = `rgba(255,90,70,${(cr.hit * 0.55).toFixed(2)})`; LOBES.forEach(p => c.fill(p)); }
  c.strokeStyle = 'rgba(255,255,255,.28)'; c.lineWidth = 1.5; LOBES.forEach(p => c.stroke(p));
  if (BRONCHI) { c.save(); c.beginPath(); c.rect(80, 40, 40, 30); c.clip(); c.strokeStyle = mixC('#f1d9d4', '#9c9490', dmg); c.lineWidth = 9; c.lineCap = 'round'; c.stroke(BRONCHI); c.restore(); }
  c.restore();
}
function drawCig(c, it) {
  const L = it.L, T = Math.max(11, L * 0.15), x0 = -L / 2, fx = L * 0.2, tip = x0 + L * 0.06;
  c.rotate(it.r);
  // paper, shaded like a cylinder
  const gp = c.createLinearGradient(0, -T / 2, 0, T / 2);
  gp.addColorStop(0, '#ffffff'); gp.addColorStop(0.55, '#ece8df'); gp.addColorStop(1, '#bdb6aa');
  c.fillStyle = gp; c.fillRect(tip, -T / 2, fx - tip, T);
  // filter
  const gf = c.createLinearGradient(0, -T / 2, 0, T / 2);
  gf.addColorStop(0, '#f2b468'); gf.addColorStop(0.55, '#d98b38'); gf.addColorStop(1, '#a3601f');
  c.fillStyle = gf; c.beginPath(); c.roundRect ? c.roundRect(fx, -T / 2, L / 2 - fx, T, [0, T * 0.3, T * 0.3, 0]) : c.rect(fx, -T / 2, L / 2 - fx, T); c.fill();
  c.fillStyle = 'rgba(120,60,15,.35)';
  for (let k = 0; k < 5; k++) { c.beginPath(); c.arc(fx + (L / 2 - fx) * (0.2 + 0.16 * k), (k % 2 ? 0.22 : -0.2) * T, T * 0.07, 0, 7); c.fill(); }
  c.fillStyle = '#e6c766'; c.fillRect(fx - 1.5, -T / 2, 3, T);
  // ash and the burning tip
  const ga = c.createLinearGradient(0, -T / 2, 0, T / 2);
  ga.addColorStop(0, '#8d8d8d'); ga.addColorStop(1, '#4a4a4a');
  c.fillStyle = ga; c.fillRect(x0, -T / 2, tip - x0, T);
  const pulse = 0.75 + 0.25 * Math.sin(cr.el * 9 + it.x);
  const ge = c.createRadialGradient(x0, 0, 0, x0, 0, T * 1.3);
  ge.addColorStop(0, `rgba(255,220,120,${pulse})`); ge.addColorStop(0.35, `rgba(255,110,50,${0.85 * pulse})`); ge.addColorStop(1, 'rgba(255,80,40,0)');
  c.fillStyle = ge; c.beginPath(); c.arc(x0, 0, T * 1.3, 0, 7); c.fill();
}
function drawPack(c, it) {
  const W = it.L * 0.64, H = it.L * 0.82, sh = it.wob ? Math.sin(it.wob * 40) * 4 * it.wob : 0;
  c.translate(sh, 0); c.rotate(it.r);
  c.fillStyle = 'rgba(0,0,0,.25)'; c.fillRect(-W / 2 + 4, -H / 2 + 5, W, H);
  const gb = c.createLinearGradient(-W / 2, 0, W / 2, 0);
  gb.addColorStop(0, '#d9d4c9'); gb.addColorStop(0.4, '#f6f3ec'); gb.addColorStop(1, '#c9c2b5');
  c.fillStyle = gb; c.fillRect(-W / 2, -H / 2, W, H);
  const gr = c.createLinearGradient(-W / 2, 0, W / 2, 0);
  gr.addColorStop(0, '#9e1f28'); gr.addColorStop(0.4, '#d23b42'); gr.addColorStop(1, '#8c1a22');
  c.fillStyle = gr; c.fillRect(-W / 2, -H / 2, W, H * 0.42);
  c.fillStyle = '#1d1d1d'; c.fillRect(-W / 2, H * 0.12, W, H * 0.38);
  // a skull on the warning band
  const k = H * 0.09;
  c.fillStyle = '#f4f1ea'; c.beginPath(); c.arc(0, H * 0.28, k, Math.PI, 0); c.lineTo(k * 0.7, H * 0.28 + k * 0.9); c.lineTo(-k * 0.7, H * 0.28 + k * 0.9); c.closePath(); c.fill();
  c.fillStyle = '#1d1d1d'; c.beginPath(); c.arc(-k * 0.4, H * 0.28, k * 0.26, 0, 7); c.arc(k * 0.4, H * 0.28, k * 0.26, 0, 7); c.fill();
  // cracks as it takes taps
  c.strokeStyle = 'rgba(40,20,20,.75)'; c.lineWidth = 2;
  if (it.hp <= 2) { c.beginPath(); c.moveTo(-W * 0.3, -H / 2); c.lineTo(-W * 0.08, -H * 0.2); c.lineTo(-W * 0.22, H * 0.05); c.stroke(); }
  if (it.hp <= 1) { c.beginPath(); c.moveTo(W / 2, -H * 0.1); c.lineTo(W * 0.12, H * 0.02); c.lineTo(W * 0.26, H * 0.3); c.stroke(); }
  // taps left
  for (let n = 0; n < 3; n++) { c.fillStyle = n < it.hp ? '#ff7a5f' : 'rgba(255,255,255,.25)'; c.beginPath(); c.arc((n - 1) * 11, -H / 2 - 10, 4, 0, 7); c.fill(); }
}
function drawDrop(c) {
  const r = 13;
  const g = c.createLinearGradient(-r, -r * 1.7, r, r);
  g.addColorStop(0, '#d4f1ff'); g.addColorStop(1, '#3ba7e0');
  c.fillStyle = g;
  c.beginPath(); c.moveTo(0, -r * 1.8); c.bezierCurveTo(r * 1.05, -r * 0.4, r, r, 0, r); c.bezierCurveTo(-r, r, -r * 1.05, -r * 0.4, 0, -r * 1.8); c.fill();
  c.fillStyle = 'rgba(255,255,255,.75)'; c.beginPath(); c.ellipse(-r * 0.38, -r * 0.05, r * 0.18, r * 0.32, 0.3, 0, 7); c.fill();
}
function crushDraw() {
  const c = cr.ctx;
  if (!c) return;
  c.setTransform(cr.dpr, 0, 0, cr.dpr, 0, 0);
  c.clearRect(0, 0, cr.w, cr.h);
  for (const d of cr.dust) { c.fillStyle = 'rgba(190,240,228,.18)'; c.beginPath(); c.arc(d.x * cr.w, d.y * cr.h, d.r, 0, 7); c.fill(); }
  c.save();
  if (cr.shake > 0 && !reduced()) c.translate(rnd(-1, 1) * 14 * cr.shake, rnd(-1, 1) * 10 * cr.shake);
  drawLungs(c, lungBox());
  for (const it of cr.items) {
    c.save(); c.translate(it.x, it.y);
    if (it.kind === 'drop') drawDrop(c); else if (it.kind === 'pack') drawPack(c, it); else drawCig(c, it);
    c.restore();
  }
  for (const p of cr.parts) {
    c.globalAlpha = Math.max(0, Math.min(1, p.life * 2)) * (p.smoke ? 0.4 : 1);
    c.fillStyle = p.color; c.beginPath(); c.arc(p.x, p.y, p.s, 0, 7); c.fill();
  }
  c.globalAlpha = 1;
  c.restore();
  c.textAlign = 'center'; c.textBaseline = 'middle'; c.lineJoin = 'round';
  for (const x of cr.texts) {
    c.globalAlpha = Math.min(1, x.life * 1.6);
    c.font = `700 ${x.big ? 30 : 24}px Sora, Figtree, system-ui, sans-serif`;
    c.lineWidth = 5; c.strokeStyle = 'rgba(3,36,31,.8)'; c.strokeText(x.text, x.x, x.y);
    c.fillStyle = x.color; c.fillText(x.text, x.x, x.y);
  }
  c.globalAlpha = 1;
  if (cr.run && cr.combo >= 3) {
    c.font = '700 22px Sora, Figtree, "Noto Kufi Arabic", system-ui, sans-serif';
    const s = t('g.combo', { n: fmtInt(cr.combo) });
    c.lineWidth = 6; c.strokeStyle = 'rgba(3,36,31,.85)'; c.strokeText(s, cr.w / 2, 70);
    c.fillStyle = '#ffd36b'; c.fillText(s, cr.w / 2, 70);
  }
  if (cr.run && cr.banner > 0) {
    const a = Math.min(1, cr.banner * 2), sc = 1 + (1.4 - Math.min(1.4, cr.banner)) * 0.08;
    c.save(); c.globalAlpha = a; c.translate(cr.w / 2, cr.h * 0.36); c.scale(sc, sc);
    c.font = `800 ${Math.round(Math.min(46, Math.max(30, cr.w * 0.1)))}px Sora, Figtree, "Noto Kufi Arabic", system-ui, sans-serif`;
    const s = t('g.level', { n: fmtInt(cr.lvl) });
    c.lineWidth = 8; c.strokeStyle = 'rgba(3,36,31,.85)'; c.strokeText(s, 0, 0);
    c.fillStyle = '#9fe4ff'; c.fillText(s, 0, 0);
    c.restore();
  }
}
function crushTap(e) {
  if (e.target.id !== 'gmCv' || !cr.run) return;
  const r = e.target.getBoundingClientRect(), x = e.clientX - r.left, y = e.clientY - r.top;
  let hit = null, bd = Infinity;
  for (const it of cr.items) { const d = Math.hypot(it.x - x, it.y - y), reach = it.kind === 'drop' ? 30 : it.kind === 'pack' ? it.L * 0.6 : it.L * 0.62; if (d < reach && d < bd) { bd = d; hit = it; } }
  if (!hit) { burst(x, y, 'rgba(255,255,255,.5)', 4, false, 90); return; }
  if (hit.kind === 'drop') { cr.items = cr.items.filter(i => i !== hit); burst(hit.x, hit.y, '#8fd8ff', 10); cr.combo = 0; return; }
  if (hit.kind === 'pack' && --hit.hp > 0) { hit.wob = 1; buzz(8); burst(hit.x, hit.y, '#f4f1ea', 5); return; }
  cr.items = cr.items.filter(i => i !== hit);
  cr.combo = cr.comboT > 0 ? cr.combo + 1 : 1; cr.comboT = 1.5;
  const pts = hit.kind === 'pack' ? 5 : 1 + Math.min(2, Math.floor(cr.combo / 5));
  const before = cr.lvl;
  cr.score += pts; cr.crushed += hit.kind === 'pack' ? 20 : 1; cr.lvl = 1 + Math.floor(cr.score / CR_LV);
  if (cr.lvl > before) { cr.banner = 1.4; buzz([20, 40, 20]); } else buzz(10);
  floatText(hit.x, hit.y - 18, '+' + fmtInt(pts), pts > 1 ? '#ffd36b' : '#ffffff', pts > 1);
  burst(hit.x, hit.y, '#f3eee4', hit.kind === 'pack' ? 18 : 10); burst(hit.x, hit.y, hit.kind === 'pack' ? '#d23b42' : '#e0913a', 8);
  crushHud();
}

/* quizzes: what is in a cigarette, and true or false; 10 questions, 15 s each */
const qz = { id: null, list: [], i: 0, score: 0, ans: null, opts: [], streak: 0, best0: 0, left: 0, tick: 0, last: 0 };
const FLAME = '<svg viewBox="0 0 20 20" aria-hidden="true"><path fill="currentColor" d="M10.6 1.5c.4 2.6-1 4-2.3 5.4C7 8.3 5.5 9.9 5.5 12.4a4.5 4.5 0 0 0 9 0c0-1.7-.7-3-1.5-4-.1 1.2-.7 2.1-1.6 2.4.6-2.9-.1-6.6-.8-9.3z"/></svg>';
const CLOCK = '<svg viewBox="0 0 20 20" aria-hidden="true"><circle cx="10" cy="11" r="6.5" fill="none" stroke="currentColor" stroke-width="1.8"/><path d="M10 7.5V11l2.2 1.6M8 2.5h4" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>';
function quizStart(id) {
  Object.assign(qz, { id, i: 0, score: 0, ans: null, streak: 0, best0: bests()[id] || 0, list: shuffle(id === 'chem' ? C.CHEMS : C.MYTHS).slice(0, C.QUIZ_LEN) });
  quizPrep(); renderQuiz();
}
function quizPrep() {
  qz.ans = null; qz.left = C.QUIZ_SEC; qz.last = performance.now();
  if (qz.id === 'chem') { const c = qz.list[qz.i]; qz.opts = shuffle([c, ...shuffle(C.CHEMS.filter(x => x !== c)).slice(0, 3)]); }
  clearInterval(qz.tick); qz.tick = setInterval(quizTick, 100);
}
function quizTick() {
  const now = performance.now(), dt = (now - qz.last) / 1000;
  qz.last = now;
  if (!gm.id || gm.id !== qz.id || qz.ans != null) { clearInterval(qz.tick); return; }
  if (document.hidden) return;
  qz.left -= dt;
  if (qz.left <= 0) { quizAnswer('__time'); return; }
  const bar = $('#gmBody .qTime i');
  if (bar) { bar.style.width = (100 * qz.left / C.QUIZ_SEC).toFixed(1) + '%'; bar.closest('.qTime').classList.toggle('low', qz.left < 5); }
}
function quizAnswer(v) {
  if (qz.ans != null) return;
  clearInterval(qz.tick);
  qz.ans = v;
  if (quizRight(v)) { qz.score++; qz.streak++; buzz(15); } else { qz.streak = 0; buzz([30, 40, 30]); }
  renderQuiz();
}
function quizRight(v) { const it = qz.list[qz.i]; return qz.id === 'chem' ? v === it : v === String(it[1]); }
function renderQuiz() {
  const n = qz.list.length;
  if (qz.i >= n) {
    clearInterval(qz.tick);
    const rec = qz.score > qz.best0;
    $('#gmBody').innerHTML = `<div class="qEnd"><div class="qS">${esc(iso(fmtInt(qz.score) + '/' + fmtInt(n)))}</div>${rec ? `<p class="gmRec">${esc(t('g.record'))}</p>` : ''}<p>${esc(t('g.' + qz.id + '.end'))}</p><p class="gmBest">${esc(t('g.best', { n: iso(fmtInt(bests()[qz.id] || 0) + '/' + fmtInt(n)) }))}</p><div class="btns"><button class="btn" type="button" data-gm="again">${esc(t('g.again'))}</button><button class="btn ghost" type="button" data-gm="close">${esc(t('sos.close'))}</button></div></div>`;
    $('#gmBody [data-gm=again]').focus({ preventScroll: true });
    return;
  }
  const it = qz.list[qz.i], chem = qz.id === 'chem';
  const q = chem ? t('g.chem.q', { chem: t('chem.' + it) }) : t('tf.' + it[0]);
  const opts = chem ? qz.opts.map(x => ({ v: x, label: t('chem.' + x + '.in') })) : [{ v: 'true', label: t('g.true') }, { v: 'false', label: t('g.false') }];
  const done = qz.ans != null;
  let fb = '';
  if (done) {
    const ok = quizRight(qz.ans), late = qz.ans === '__time';
    const ex = chem ? cap(t('g.chem.a', { chem: t('chem.' + it), thing: t('chem.' + it + '.in') })) : t('tf.' + it[0] + '.a');
    fb = `<div class="qFb ${ok ? 'ok' : 'no'}" role="status"><b class="${ok ? 'ok' : 'no'}">${esc(t(ok ? 'g.right' : late ? 'g.time' : 'g.wrong'))}</b><p>${esc(ex)}</p>${chem ? '<small>American Lung Association</small>' : ''}</div><button class="btn" type="button" data-gm="next">${esc(t('g.next'))}</button>`;
  }
  const dots = qz.list.map((_, k) => `<i class="${k < qz.i ? 'on' : k === qz.i ? 'now' : ''}"></i>`).join('');
  const streak = qz.streak >= 2 ? `<span class="qStreak">${FLAME}${esc(t('g.streak', { n: fmtInt(qz.streak) }))}</span>` : '';
  const L = document.documentElement.dir === 'rtl' ? ['أ', 'ب', 'ج', 'د'] : ['A', 'B', 'C', 'D'];
  $('#gmBody').innerHTML = `<div class="qz"><div class="qTop"><span>${esc(iso(fmtInt(qz.i + 1) + ' / ' + fmtInt(n)))}</span>${streak}<span>${esc(t('g.score', { n: fmtInt(qz.score) }))}</span></div><div class="qDots" aria-hidden="true">${dots}</div><div class="qCard"><span class="qIc" aria-hidden="true">${G_IC[qz.id]}</span><p class="qQ">${esc(q)}</p><div class="qTime${done ? ' stop' : ''}${!done && qz.left < 5 ? ' low' : ''}" aria-hidden="true">${CLOCK}<span><i style="width:${(done ? 0 : 100 * qz.left / C.QUIZ_SEC).toFixed(1)}%"></i></span></div></div><div class="qOpts${chem ? '' : ' qTF'}">${opts.map((o, k) => { const cls = done ? (quizRight(o.v) ? ' ok' : o.v === qz.ans ? ' no' : ' dim') : ''; return `<button class="qOpt${cls}" type="button" data-opt="${esc(o.v)}"${done ? ' disabled' : ''}>${chem ? `<em aria-hidden="true">${L[k]}</em>` : ''}<span>${esc(o.label)}</span>${done && quizRight(o.v) ? CHECK : ''}</button>`; }).join('')}</div>${fb}</div>`;
  if (done) $('#gmBody [data-gm=next]').focus({ preventScroll: true });
}
function renderGame() {
  if (!gm.id) return;
  renderGameHead();
  if (gm.id === 'crush') { if (cr.run) crushHud(); else crushCover(gm.cover); } else renderQuiz();
}

onInit(() => {
  $('#gmClose').addEventListener('click', closeGame);
  $('#gmBody').addEventListener('pointerdown', crushTap);
  $('#gmBody').addEventListener('click', e => {
    const b = e.target.closest('[data-gm],[data-opt]');
    if (!b) return;
    if (b.dataset.opt != null) { quizAnswer(b.dataset.opt); return; }
    const a = b.dataset.gm;
    if (a === 'start') crushStart();
    else if (a === 'again') quizStart(qz.id);
    else if (a === 'next') { qz.i++; if (qz.i < qz.list.length) quizPrep(); else setBest(qz.id, qz.score); renderQuiz(); }
    else if (a === 'close') closeGame();
  });
  window.addEventListener('resize', () => { if (gm.id === 'crush') { crushSize(); crushDraw(); } });
});
