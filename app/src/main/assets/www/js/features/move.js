/* Sport page: routine cards and the workout player. */
page('move', { render: () => renderMove() });
page('games', { tab: 'move', parent: 'move', title: 'move.games', render: () => renderMove() });

/* ---------- activity: short workouts and games ---------- */
const R_IC = {
  craving: ic('<path d="M11 2 4.5 11H9l-1 7 6.5-9H10z"/>'),
  lungs: ic('<path d="M10 2.5v5M10 7.5c-1 1-2.2 1.6-3 1.6M10 7.5c1 1 2.2 1.6 3 1.6"/><path d="M8.3 5.5C6 4.8 3 7.6 3 12.2c0 2.6 1.2 4.3 3.2 4.3 1.7 0 2.5-1.3 2.5-3.3M11.7 5.5C14 4.8 17 7.6 17 12.2c0 2.6-1.2 4.3-3.2 4.3-1.7 0-2.5-1.3-2.5-3.3"/>'),
  anywhere: ic('<rect x="3" y="4" width="14" height="9" rx="1.6"/><path d="M7 17h6M10 13v4"/>'),
  morning: ic('<circle cx="10" cy="10" r="3.4"/><path d="M10 2.5v1.8M10 15.7v1.8M2.5 10h1.8M15.7 10h1.8M4.7 4.7l1.3 1.3M14 14l1.3 1.3M4.7 15.3 6 14M14 6l1.3-1.3"/>'),
};
const G_IC = {
  crush: ic('<path d="M3 13.5h10.5v2.5H3z"/><path d="M13.5 13.5H17v2.5h-3.5"/><path d="M5 10.5c0-2 2-2 2-4s-1.5-2.5-1.5-4M9 10.5c0-2 2-2 2-4"/>'),
  chem: ic('<path d="M7.5 2.5h5M8.5 2.5v5.2L3.8 15a1.6 1.6 0 0 0 1.4 2.5h9.6a1.6 1.6 0 0 0 1.4-2.5l-4.7-7.3V2.5"/><path d="M5.8 12h8.4"/>'),
  tf: ic('<path d="M3 6.5l2 2 3.5-4M11.5 4.5l5 5M16.5 4.5l-5 5"/><path d="M3 13.5h14M3 16.5h9"/>'),
};
const GAMES = ['crush', 'chem', 'tf'];
// the pose on each workout card, and a small picture for each game
const R_POSE = { craving: ['jacks', 0.33], lungs: ['opener', 1.6], anywhere: ['side', 2], morning: ['squat', 1.2] };
const LUNG_ART = '<path d="M92 64C88 50 80 44 70 46 44 52 22 88 18 128 15 158 30 178 56 177 78 176 92 162 93 138Z"/><path d="M108 64C112 50 120 44 130 46 156 52 178 88 182 128 185 158 170 178 144 177 122 176 108 162 107 138Z"/>';
const G_ART = {
  crush: `<svg class="ill" viewBox="0 0 320 168" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs><radialGradient id="gaL" cx=".45" cy=".45" r=".7"><stop offset="0" stop-color="#ffc9d4"/><stop offset=".6" stop-color="#f2899f"/><stop offset="1" stop-color="#c9566f"/></radialGradient><linearGradient id="gaF" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#f2b468"/><stop offset="1" stop-color="#a3601f"/></linearGradient></defs><g transform="translate(108 30) scale(.62)" fill="url(#gaL)">${LUNG_ART}<rect x="93" y="0" width="14" height="60" rx="6" fill="#f1d9d4"/></g><g transform="translate(206 44) rotate(28)"><rect x="-44" y="-7" width="60" height="14" fill="#f6f3ec"/><rect x="16" y="-7" width="26" height="14" rx="3" fill="url(#gaF)"/><rect x="-50" y="-7" width="7" height="14" fill="#6b6b6b"/><circle cx="-50" cy="0" r="10" fill="#ff8a4c" opacity=".45"/></g><g transform="translate(86 78) rotate(-24)"><rect x="-30" y="-6" width="40" height="12" fill="#f6f3ec"/><rect x="10" y="-6" width="20" height="12" rx="3" fill="url(#gaF)"/><rect x="-35" y="-6" width="6" height="12" fill="#6b6b6b"/></g><path d="M90 42l10 6M106 34l2 12M76 50l12 2" stroke="#ffd36b" stroke-width="3" stroke-linecap="round"/><path d="M254 116c0-10 10-12 10-20M264 120c0-8 8-10 8-17" stroke="rgba(255,255,255,.25)" stroke-width="4" fill="none" stroke-linecap="round"/></svg>`,
  chem: `<svg class="ill" viewBox="0 0 320 168" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><defs><linearGradient id="gaQ" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#b6f36b"/><stop offset="1" stop-color="#4fae3a"/></linearGradient></defs><g transform="translate(160 20)"><path d="M-14 0h28v44l40 74a12 12 0 0 1-10 18h-88a12 12 0 0 1-10-18l40-74z" fill="rgba(255,255,255,.14)" stroke="rgba(255,255,255,.55)" stroke-width="3"/><path d="M-35 78h70l18 34a12 12 0 0 1-10 18h-86a12 12 0 0 1-10-18z" fill="url(#gaQ)" opacity=".9"/><rect x="-18" y="-6" width="36" height="9" rx="4" fill="rgba(255,255,255,.55)"/><circle cx="-12" cy="98" r="5" fill="rgba(255,255,255,.5)"/><circle cx="10" cy="110" r="3.5" fill="rgba(255,255,255,.5)"/><circle cx="4" cy="64" r="4" fill="rgba(182,243,107,.7)"/><circle cx="-6" cy="46" r="3" fill="rgba(182,243,107,.55)"/></g><g transform="translate(66 108)" fill="#ffd36b"><circle r="18" fill="rgba(255,211,107,.16)"/><path d="M-6-8a6 6 0 1 1 6 6v4M0 9v1" stroke="#ffd36b" stroke-width="3.4" fill="none" stroke-linecap="round"/></g><g transform="translate(254 62)"><circle r="16" fill="rgba(255,138,92,.2)"/><path d="M-6-9a6 6 0 1 1 6 6v4M0 8v1" stroke="#ff9b85" stroke-width="3.2" fill="none" stroke-linecap="round"/></g></svg>`,
  tf: `<svg class="ill" viewBox="0 0 320 168" preserveAspectRatio="xMidYMid slice" aria-hidden="true"><g transform="translate(112 84)"><circle r="40" fill="#7fe3c8"/><path d="M-17 1l11 11 23-25" stroke="#03241f" stroke-width="9" fill="none" stroke-linecap="round" stroke-linejoin="round"/></g><g transform="translate(208 84)"><circle r="40" fill="#ff7a5f"/><path d="M-14-14l28 28M14-14l-28 28" stroke="#2a0b05" stroke-width="9" stroke-linecap="round"/></g><circle cx="60" cy="40" r="6" fill="rgba(255,255,255,.18)"/><circle cx="270" cy="132" r="8" fill="rgba(255,255,255,.12)"/><circle cx="160" cy="26" r="4" fill="rgba(255,255,255,.2)"/></svg>`,
};
const BEST = 'nafas.games';
// Best scores per game; anything saved that is not a count is left out.
const bests = () => {
  const out = {};
  try {
    const b = JSON.parse(window.localStorage.getItem(BEST));
    if (b && typeof b === 'object') for (const g of GAMES) if (Number.isFinite(b[g]) && b[g] >= 0) out[g] = b[g];
  } catch (e) { /* unreadable: no best scores */ }
  return out;
};
function setBest(g, n) {
  const b = bests();
  if (b[g] >= n) return;
  b[g] = n;
  try { window.localStorage.setItem(BEST, JSON.stringify(b)); } catch (e) { /* storage blocked */ }
}
const fmtMin = sec => t('dur.m', { n: fmtInt(Math.max(1, Math.round(sec / 60))) });
const moves = () => state.events.filter(e => e.type === 'move').length;
function renderMove() {
  $('#mvCount').textContent = t('move.count', { n: fmtInt(moves()) });
  const fig = (ex, at) => window.NafasRig ? `<svg class="fig" viewBox="${window.NafasRig.VIEWBOX}" aria-hidden="true">${window.NafasRig.svg(ex, at)}</svg>` : '';
  $('#routines').innerHTML = Object.keys(C.ROUTINES).map(id => `<button class="card cv" type="button" data-routine="${id}"><span class="cvV"><span class="cI">${R_IC[id]}</span><span class="chip">${esc(fmtMin(C.routineSec(id)))}</span>${fig(...R_POSE[id])}</span><span class="cvB"><h3>${esc(t('r.' + id))}</h3><p>${esc(t('r.' + id + '.d'))}</p><span class="meta"><span></span><span class="go">${esc(t('w.start'))}</span></span></span></button>`).join('');
  const b = bests();
  $('#gameCards').innerHTML = GAMES.map(g => `<button class="card cv gm" type="button" data-game="${g}"><span class="cvV"><span class="cI">${G_IC[g]}</span>${b[g] != null ? `<span class="chip">${esc(t('g.best', { n: fmtInt(b[g]) }))}</span>` : ''}${G_ART[g]}</span><span class="cvB"><h3>${esc(t('g.' + g))}</h3><p>${esc(t('g.' + g + '.d'))}</p><span class="meta"><span></span><span class="go">${esc(t('g.play'))}</span></span></span></button>`).join('');
}

/* workout player: 3 s to get ready, then each move on a ring countdown */
const READY = 3;
const wk = { id: null, i: -1, left: 0, len: 1, paused: false, timer: 0, last: 0, done: false, raf: 0, at: 0, fr: 0, drawn: '' };
const overlayOpen = () => !$('#work').hidden || !$('#game').hidden || !$('#sos').hidden;
function lockScroll(on) { document.body.style.overflow = on ? 'hidden' : ''; }
function openWork(id) {
  Object.assign(wk, { id, i: -1, left: READY, len: READY, paused: false, last: performance.now(), done: false });
  $('#wkRun').hidden = false; $('#wkDone').hidden = true;
  $('#work').hidden = false; $('#work').scrollTop = 0;
  lockScroll(true);
  renderWork();
  clearInterval(wk.timer); wk.timer = setInterval(workTick, 200);
  cancelAnimationFrame(wk.raf); wk.fr = performance.now(); wk.raf = requestAnimationFrame(workFrame);
  $('#wkSkip').focus({ preventScroll: true });
}
function workTick() {
  const now = performance.now(), dt = (now - wk.last) / 1000;
  wk.last = now;
  if (wk.paused || document.hidden || wk.done) return;
  wk.left -= dt;
  if (wk.left <= 0) workNext(); else renderWorkTime();
}
function workNext() {
  const steps = C.ROUTINES[wk.id];
  wk.i += 1;
  if (wk.i >= steps.length) { workDone(); return; }
  wk.left = wk.len = steps[wk.i][1];
  wk.at = 0;
  buzz([60, 40, 60]);
  renderWork();
}
/* the figure: a drawn person posed for the move, about 30 frames a second */
const wkEx = () => C.ROUTINES[wk.id][Math.max(0, wk.i)][0];
function drawMan() {
  if (!wk.id || wk.done || !window.NafasRig) return;
  const ex = wkEx(), still = wk.i < 0 || reduced();
  const key = still ? ex + ':still' : ex + ':' + Math.round(wk.at * 30);
  if (key === wk.drawn) return;
  wk.drawn = key;
  $('#man').innerHTML = window.NafasRig.svg(ex, still ? null : wk.at);
}
function workFrame(now) {
  const dt = Math.min(0.1, (now - wk.fr) / 1000);
  wk.fr = now;
  if (!wk.id || wk.done) return;
  if (!wk.paused && !document.hidden && wk.i >= 0) wk.at += dt;
  drawMan();
  wk.raf = requestAnimationFrame(workFrame);
}
function renderWork() {
  if (!wk.id) return;
  $('#wkT').textContent = t('r.' + wk.id);
  $('#wkSub').textContent = fmtMin(C.routineSec(wk.id));
  if (wk.done) { $('#wkCount').textContent = t('move.count', { n: fmtInt(moves()) }); return; }
  const steps = C.ROUTINES[wk.id], ready = wk.i < 0, ex = steps[Math.max(0, wk.i)][0];
  const man = $('#man');
  if (man.dataset.ex !== ex) man.dataset.ex = ex;
  drawMan();
  $('#wkName').textContent = ready ? t('w.ready') : t('ex.' + ex);
  $('#wkTx').textContent = ready ? t('w.next', { name: t('ex.' + ex) }) : t('ex.' + ex + '.t');
  const nx = steps[wk.i + 1];
  $('#wkNext').textContent = !ready && nx ? t('w.next', { name: t('ex.' + nx[0]) }) : '';
  $('#wkDots').innerHTML = steps.map((_, k) => `<i class="${k < wk.i ? 'on' : k === wk.i ? 'now' : ''}"></i>`).join('');
  $('#wkPause').textContent = t(wk.paused ? 'w.resume' : 'w.pause');
  renderWorkTime();
}
function renderWorkTime() {
  const sec = Math.max(0, Math.ceil(wk.left));
  $('#wkSec').textContent = wk.i < 0 ? String(sec) : Math.floor(sec / 60) + ':' + pad(sec % 60);
  $('#wkArc').style.width = (100 * (1 - Math.max(0, wk.left) / wk.len)).toFixed(1) + '%';
  const box = wk.i >= 0 && C.ROUTINES[wk.id][wk.i][0] === 'box';
  $('#wkPh').textContent = box ? t(['sos.in', 'sos.hold', 'sos.out', 'sos.hold'][Math.floor((wk.at % 16) / 4)]) : '';
}
function workDone() {
  clearInterval(wk.timer); cancelAnimationFrame(wk.raf);
  wk.done = true;
  addEvent('move', { kind: wk.id });
  buzz([30, 60, 90]);
  $('#wkRun').hidden = true; $('#wkDone').hidden = false;
  renderWork();
  $('#wkFinish').focus({ preventScroll: true });
}
function closeWork() {
  clearInterval(wk.timer); cancelAnimationFrame(wk.raf);
  wk.drawn = '';
  wk.id = null;
  $('#work').hidden = true;
  lockScroll(false);
}

onInit(() => {
  $('#routines').addEventListener('click', e => { const b = e.target.closest('[data-routine]'); if (b) openWork(b.dataset.routine); });
  $('#gameCards').addEventListener('click', e => { const b = e.target.closest('[data-game]'); if (b) openGame(b.dataset.game); });
  $('#wkClose').addEventListener('click', closeWork);
  $('#wkFinish').addEventListener('click', closeWork);
  $('#wkSkip').addEventListener('click', workNext);
  $('#wkPause').addEventListener('click', () => { wk.paused = !wk.paused; wk.last = performance.now(); renderWork(); });
});
