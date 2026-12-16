/* Nafas base: shared helpers, icons, formatting, translation, state changes and toasts. Loaded first; every other file uses these. */
const C = window.NafasCore, I = window.NafasI18n;
const $ = s => document.querySelector(s), $$ = s => [...document.querySelectorAll(s)];
const esc = s => String(s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const KEY = 'nafas.v1';
const PRESETS = ['health', 'family', 'money', 'breath', 'sport', 'free', 'smell', 'kids'];
const navLangs = (navigator.languages && navigator.languages.length) ? navigator.languages : [navigator.language || 'en'];
const CHECK = '<svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true"><path d="M4.5 10.5l3.5 3.5 7.5-8" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';
const BIN = '<svg width="20" height="20" viewBox="0 0 20 20" aria-hidden="true"><path d="M4 6h12M8 6V4h4v2M6 6l1 10h6l1-10" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/></svg>';

/* dial ticks, drawn once: 60 marks like an instrument face */
function ticks(el, cx, r1, r2, n) {
  let h = '';
  for (let i = 0; i < n; i++) {
    const a = i / n * 2 * Math.PI - Math.PI / 2, long = i % 5 === 0, ri = long ? r1 - 4 : r1;
    h += `<line x1="${(cx + ri * Math.cos(a)).toFixed(1)}" y1="${(cx + ri * Math.sin(a)).toFixed(1)}" x2="${(cx + r2 * Math.cos(a)).toFixed(1)}" y2="${(cx + r2 * Math.sin(a)).toFixed(1)}" stroke="rgba(255,255,255,${long ? .3 : .14})" stroke-width="${long ? 2 : 1.2}" stroke-linecap="round"/>`;
  }
  el.innerHTML = h;
}
ticks($('#ticks'), 150, 112, 117, 60);
ticks($('#inTicks'), 110, 74, 78, 48);
const FACE = $('#selfiePrev').innerHTML;
const RING = '<svg viewBox="0 0 132 132" aria-hidden="true"><circle cx="66" cy="66" r="58" fill="url(#gAir)"/><circle cx="66" cy="66" r="56" fill="none" stroke="url(#gArc)" stroke-width="9"/><circle cx="66" cy="66" r="34" fill="#7fe3c8" opacity=".16"/><path d="M50 67l11 11 22-25" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/></svg>';
const SUN = '<svg viewBox="0 0 132 132" aria-hidden="true"><circle cx="66" cy="66" r="62" fill="url(#gAir)"/><circle cx="66" cy="66" r="58" fill="none" stroke="rgba(127,227,200,.25)" stroke-width="1.5"/><circle cx="66" cy="66" r="46" fill="url(#gBreath)"/></svg>';
/* vibrate only after the person has touched the page (browsers refuse and log it before that) */
const buzz = pat => {
  try {
    const ua = navigator.userActivation;
    if (navigator.vibrate && (!ua || ua.hasBeenActive)) navigator.vibrate(pat);
  } catch (e) { /* not allowed here */ }
};
const reduced = () => window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
const ic = d => `<svg viewBox="0 0 20 20" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const TRIG_IC = {
  coffee: ic('<path d="M3.5 8h10v4.5a4 4 0 0 1-4 4h-2a4 4 0 0 1-4-4z"/><path d="M13.5 9h1.3a2.4 2.4 0 0 1 0 4.8h-1.3M7 3v2.2M10 3v2.2"/>'),
  meal: ic('<path d="M5 3v5a2 2 0 0 0 4 0V3M7 8v9M14 17V3c2 1.2 3 3.4 3 6.5h-3"/>'),
  stress: ic('<path d="M11 2 4.5 11H9l-1 7 6.5-9H10z"/>'),
  alcohol: ic('<path d="M6 3h8l-.4 3.8a3.6 3.6 0 0 1-7.2 0z"/><path d="M10 10.4V16M7 17h6"/>'),
  friends: ic('<circle cx="7" cy="7" r="2.6"/><circle cx="13.8" cy="7.6" r="2.1"/><path d="M2.5 16.5c.5-3 2.2-4.6 4.5-4.6s4 1.6 4.5 4.6M12.2 12.2c2.6-.5 4.7 1 5.3 4.3"/>'),
  bored: ic('<path d="M5 3h10M5 17h10M6 3c0 4 4 5 4 7s-4 3-4 7M14 3c0 4-4 5-4 7s4 3 4 7"/>'),
  driving: ic('<circle cx="10" cy="10" r="7"/><circle cx="10" cy="10" r="1.8"/><path d="M3.4 9h4.8M11.8 9h4.8M10 11.8V17"/>'),
  morning: ic('<path d="M2.5 15h15M6 15a4 4 0 0 1 8 0M10 4v3M4.3 8.3l1.6 1.6M15.7 8.3l-1.6 1.6"/>'),
};
// Press and hold until done; a click from assistive tech (no pointer) counts at once.
function holdable(el, ms, paint, done) {
  let at = 0, raf = 0, locked = false;
  const frame = () => {
    if (!at) return;
    const f = Math.min(1, (performance.now() - at) / ms);
    paint(f);
    if (f >= 1) { at = 0; locked = true; done(); return; }
    raf = requestAnimationFrame(frame);
  };
  const begin = () => { if (locked || at) return; at = performance.now(); buzz(12); raf = requestAnimationFrame(frame); };
  const end = () => { if (!at) return; at = 0; cancelAnimationFrame(raf); paint(0); };
  el.addEventListener('pointerdown', e => { if (e.button > 0) return; try { el.setPointerCapture(e.pointerId); } catch (err) { /* ignore */ } begin(); });
  ['pointerup', 'pointercancel', 'lostpointercapture'].forEach(n => el.addEventListener(n, end));
  el.addEventListener('keydown', e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); if (!e.repeat) begin(); } });
  el.addEventListener('keyup', e => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); end(); } });
  el.addEventListener('click', e => { if (e.detail === 0 && !at && !locked) { locked = true; paint(1); done(); } });
  el.addEventListener('contextmenu', e => e.preventDefault());
  return { reset() { locked = false; at = 0; cancelAnimationFrame(raf); paint(0); }, get locked() { return locked; } };
}

/* ---------- formatting ---------- */
const fmtInt = n => new Intl.NumberFormat(loc(), { maximumFractionDigits: 0 }).format(Math.floor(n));
const fmt1 = n => new Intl.NumberFormat(loc(), { maximumFractionDigits: 1 }).format(Math.floor(n * 10) / 10);
const pct = f => new Intl.NumberFormat(loc(), { style: 'percent', maximumFractionDigits: 0 }).format(f);
// In right-to-left text a Latin amount such as "12.50 US$" is kept in one left-to-right piece.
const iso = str => I.dir(lang) === 'rtl' && !/[\u0600-\u06FF]/.test(str) ? '\u2066' + str.replace(/[\u200e\u200f]/g, '') + '\u2069' : str;
const money = n => iso(C.formatMoney(n, state.profile.currency, loc()));
const pad = n => String(n).padStart(2, '0');
function fmtDur(ms) {
  const min = Math.max(1, Math.ceil(ms / C.MIN));
  const d = Math.floor(min / 1440), h = Math.floor((min % 1440) / 60), m = min % 60;
  if (d >= 730) return t('dur.y', { n: fmtInt(d / 365.25) });
  if (d >= 61) return t('dur.mo', { n: fmtInt(d / 30.44) });
  if (d) return t('dur.d', { n: fmtInt(d) }) + (h ? ' ' + t('dur.h', { n: h }) : '');
  if (h) return t('dur.h', { n: h }) + (m ? ' ' + t('dur.m', { n: m }) : '');
  return t('dur.m', { n: m });
}
function fmtSpan(ms) {
  const d = Math.floor(ms / C.DAY), h = Math.floor((ms % C.DAY) / C.HOUR), m = Math.floor((ms % C.HOUR) / C.MIN);
  if (d) return fmtInt(d) + ' ' + I.dayWord(lang, d);
  if (h) return t('dur.h', { n: h });
  return t('dur.m', { n: m });
}
const toLocalInput = ms => { const d = new Date(ms); return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + 'T' + pad(d.getHours()) + ':' + pad(d.getMinutes()); };
function fromLocalInput(v) {
  const m = /^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2})/.exec(v || '');
  return m ? new Date(+m[1], m[2] - 1, +m[3], +m[4], +m[5]).getTime() : NaN;
}
const reasonText = r => r.charAt(0) === '@' ? t('reason.' + r.slice(1)) : r;

/* ---------- i18n ---------- */
const tag = c => c === 'aeb-latn' ? 'aeb-Latn' : c === 'aeb' ? 'aeb-Arab' : c;
const langButtons = attr => I.LANGS.map(l => `<button class="lg" type="button" data-${attr}="${esc(l.code)}" lang="${esc(tag(l.code))}" dir="${l.dir || 'ltr'}" aria-pressed="${l.code === lang}">${esc(l.label)}</button>`).join('');
function applyLang() {
  const html = document.documentElement, rtl = I.dir(lang) === 'rtl';
  const flip = html.dir !== (rtl ? 'rtl' : 'ltr');
  html.lang = tag(lang);
  html.dir = rtl ? 'rtl' : 'ltr';
  $$('[data-t]').forEach(el => { el.textContent = t(el.dataset.t); });
  $$('[data-tp]').forEach(el => { el.placeholder = t(el.dataset.tp); });
  $$('[data-ta]').forEach(el => { el.setAttribute('aria-label', t(el.dataset.ta)); });
  $('#introLangL').textContent = (I.LANGS.find(l => l.code === lang) || I.LANGS[2]).label;
  $('#langList').innerHTML = langButtons('lang');
  if (!$('#intro').hidden) { renderIntro(); if (flip) goSlide(slideI, true); }
  if (!$('#ob').hidden) renderOb();
  renderPhotos();
  if (!$('#app').hidden) renderAll();
  if (!$('#work').hidden) renderWork();
  if (!$('#game').hidden) renderGame();
}

/* ---------- reasons chips ---------- */
function renderChips(box, list, presets) {
  const own = list.filter(r => r.charAt(0) !== '@');
  const pre = presets ? PRESETS.map(k => `<button class="chip" type="button" data-reason="${k}" aria-pressed="${list.includes('@' + k)}">${esc(t('reason.' + k))}</button>`).join('') : '';
  box.innerHTML = pre + own.map(r => `<span class="chip" aria-pressed="true">${esc(r)}<button class="x" type="button" data-rm="${esc(r)}" aria-label="${esc(t('common.remove'))}">×</button></span>`).join('');
}
function chipClick(e, list, after) {
  const b = e.target.closest('[data-reason],[data-rm]');
  if (!b) return;
  const v = b.dataset.reason ? '@' + b.dataset.reason : b.dataset.rm;
  const i = list.indexOf(v);
  if (i >= 0) list.splice(i, 1); else list.push(v);
  after();
}
function addOwn(input, list, after) {
  const v = input.value.trim().slice(0, 200);
  if (!v || list.includes(v)) { input.value = ''; return; }
  list.push(v); input.value = ''; after();
}

const stats = () => C.computeStats(state.profile, state.events, Date.now());

/* ---------- events ---------- */
function addEvent(type, extra) {
  const e = { id: C.uid(), type, at: Date.now(), ...extra };
  state.events.push(e); save(); pushEvent(e); renderAll();
  return e;
}
function touchProfile(patch) {
  state.profile = { ...state.profile, ...patch, updatedAt: Date.now() };
  save(); pushProfile(); renderAll();
}
function restart() {
  addEvent('restart');
  const quitAt = Date.now();
  touchProfile({ quitAt, seen: C.unlocked(C.computeStats({ ...state.profile, quitAt }, state.events, quitAt)) });
  toast(t('toast.restart'));
}

// Numbers kept on one line (money, counts) that a long currency or a big amount can push out of their
// box: every visible .fit gets a smaller font until it fits, down to 60% of its own size.
function fitText() {
  for (const el of document.querySelectorAll('.fit')) {
    el.style.fontSize = '';
    const w = el.clientWidth;
    if (!w || el.scrollWidth <= w + 1) continue;
    const fs = parseFloat(getComputedStyle(el).fontSize);
    el.style.fontSize = Math.max(fs * 0.6, fs * w / el.scrollWidth - 0.25).toFixed(2) + 'px';
  }
}

let toastTimer;
function toast(msg, undo) {
  $('#toastMsg').textContent = msg;
  const u = $('#toastUndo');
  u.hidden = !undo; u.onclick = undo ? () => { undo(); $('#toast').hidden = true; } : null;
  $('#toast').hidden = false;
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => { $('#toast').hidden = true; }, undo ? 6000 : 3200);
}
