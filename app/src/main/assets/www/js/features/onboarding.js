/* Intro slides, life calculator, onboarding steps and the hold-to-promise. */
/* ---------- intro: slides, swipe or buttons or arrow keys ---------- */
let slideI = 0, calcN = 15, calcSet = false;
const slidesEl = $('#slides'), NS = slidesEl.children.length, LAST = NS - 1;
$('#inDots').innerHTML = '<i></i>'.repeat(NS);
function renderCalc() {
  const d = Math.round(C.lifeLostDays(calcN));
  $('#calcN').textContent = fmtInt(calcN);
  $('#calcD').textContent = fmtInt(d);
  $('#calcDU').textContent = I.dayWord(lang, d);
}
function renderIntro() {
  $$('#inDots i').forEach((d, k) => d.classList.toggle('on', k === slideI));
  $('#intro').classList.toggle('inPh', slidesEl.children[slideI].classList.contains('inPh'));
  $('#inNext').textContent = t(slideI === LAST ? 'intro.start' : 'intro.next');
  $('#inSkip').hidden = slideI === LAST;
  [...slidesEl.children].forEach((sl, k) => { sl.setAttribute('aria-label', (k + 1) + ' / ' + NS); sl.inert = k !== slideI; });
  renderCalc();
}
function goSlide(i, instant) {
  slideI = Math.max(0, Math.min(LAST, i));
  slidesEl.children[slideI].scrollIntoView({ behavior: instant || reduced() ? 'auto' : 'smooth', inline: 'center', block: 'nearest' });
  renderIntro();
}
function openIntro() {
  $('#app').hidden = true; $('#top').hidden = true; $('#ob').hidden = true;
  $('#intro').hidden = false;
  applyLang();
  goSlide(0, true);
}
function startOb() {
  $('#intro').hidden = true;
  $('#ob').hidden = false;
  ob.step = 0;
  if (calcSet && !$('#perDay').value) $('#perDay').value = calcN;
  applyLang();
  $('#ob').scrollTop = 0;
  $('#obNext').focus({ preventScroll: true });
}

/* ---------- onboarding ---------- */
const ob = { step: 0, mode: 'now', reasons: [], currency: C.guessCurrency(navLangs) };
function renderOb() {
  $$('.obStep').forEach(s => { s.hidden = +s.dataset.step !== ob.step; });
  $$('#obDots i').forEach((d, i) => d.classList.toggle('on', i <= ob.step));
  $('#obStepL').textContent = t('ob.step', { n: ob.step + 1, total: 4 });
  $('#obNext').hidden = ob.step === 3;
  $('#quitNow').setAttribute('aria-pressed', ob.mode === 'now');
  $('#quitPick').setAttribute('aria-pressed', ob.mode === 'pick');
  $('#quitAtF').hidden = ob.mode !== 'pick';
  if (ob.step === 1) { setCur($('#currency'), $('#currency').dataset.value || ob.currency); obPreview(); }
  renderChips($('#obReasons'), ob.reasons, true);
}
function obPreview() {
  const h = readHabits('');
  const ok = !C.validateProfile({ ...h, quitAt: 0 }).length;
  $('#obPreview').textContent = ok ? t('ob.preview', { money: iso(C.formatMoney(h.perDay * 365 * h.packPrice / h.perPack, h.currency, loc())) }) : '';
}
function setErr(id, key) { const el = $('#e-' + id); if (el) el.textContent = key ? t('err.' + key) : ''; }
function readHabits(prefix) {
  const g = id => $('#' + prefix + id);
  return {
    perDay: C.parseNum(g(prefix ? 'PerDay' : 'perDay').value),
    perPack: C.parseNum(g(prefix ? 'PerPack' : 'perPack').value),
    packPrice: C.parseNum(g(prefix ? 'PackPrice' : 'packPrice').value),
    currency: g(prefix ? 'Currency' : 'currency').dataset.value || '',
  };
}
function checkHabits(p, prefix) {
  const bad = C.validateProfile({ ...p, quitAt: 0 });
  const ids = prefix ? { perDay: 'pfPerDay', perPack: 'pfPerPack', packPrice: 'pfPackPrice' } : { perDay: 'perDay', perPack: 'perPack', packPrice: 'packPrice' };
  for (const f of ['perDay', 'perPack', 'packPrice']) setErr(ids[f], bad.includes(f) ? f : null);
  const first = ['perDay', 'perPack', 'packPrice'].find(f => bad.includes(f));
  if (first) $('#' + ids[first]).focus();
  return !bad.length;
}
const validQuit = ms => Number.isFinite(ms) && ms <= Date.now() + 366 * C.DAY && ms >= Date.UTC(1950, 0, 1);

function obNext() {
  if (ob.step === 0 && ob.mode === 'pick') {
    const ms = fromLocalInput($('#quitAt').value);
    if (!validQuit(ms)) { setErr('quitAt', 'quitAt'); $('#quitAt').focus(); return; }
    setErr('quitAt', null);
  }
  if (ob.step === 1 && !checkHabits(readHabits(''), '')) return;
  ob.step = Math.min(3, ob.step + 1);
  renderOb();
  $('#ob').scrollTop = 0;
}
function obBack() {
  if (ob.step === 0) { openIntro(); goSlide(LAST, true); return; }
  ob.step -= 1; renderOb(); $('#ob').scrollTop = 0;
}
function obFinish() {
  const h = readHabits('');
  if (!checkHabits(h, '')) { ob.step = 1; renderOb(); return false; }
  const quitAt = ob.mode === 'pick' ? fromLocalInput($('#quitAt').value) : Date.now();
  const profile = { ...h, quitAt: validQuit(quitAt) ? quitAt : Date.now(), lang, reasons: ob.reasons.slice(), goal: null, updatedAt: Date.now() };
  profile.seen = C.unlocked(C.computeStats(profile, state.events, Date.now()));
  state.profile = profile;
  save(); pushProfile();
  enterApp();
  openParty(t(ob.mode === 'now' ? 'party.start' : 'party.title'), '', t('party.startSub'), '', SUN);
  return true;
}

/* promise: hold the circle for 1.6 s */
const PC = 2 * Math.PI * 46;
function setPromise(f) { $('#promRing').style.strokeDashoffset = String(PC * (1 - f)); $('#promise').style.setProperty('--p', f.toFixed(3)); }
function promiseDone() {
  setPromise(1);
  $('#promise').classList.add('done');
  buzz([30, 60, 90]);
  setTimeout(() => { if (!obFinish()) resetPromise(); }, reduced() ? 0 : 500);
}
const promiseHold = holdable($('#promise'), 1600, setPromise, promiseDone);
function resetPromise() { promiseHold.reset(); $('#promise').classList.remove('done'); }

onInit(() => {
  $('#introLang').addEventListener('click', () => $('#langDlg').showModal());
  $('#langClose').addEventListener('click', () => $('#langDlg').close());
  $('#langList').addEventListener('click', e => {
    const l = e.target.closest('[data-lang]');
    if (!l) return;
    lang = l.dataset.lang;
    $('#langDlg').close();
    applyLang();
  });
  $('#inNext').addEventListener('click', () => { if (slideI === LAST) startOb(); else goSlide(slideI + 1); });
  // calculator stepper: tap for one, hold to run
  [['#calcMinus', -1], ['#calcPlus', 1]].forEach(([sel, d]) => {
    const b = $(sel);
    let rep = 0, wait = 0;
    const step = () => { const v = Math.max(1, Math.min(80, calcN + d)); if (v !== calcN) { calcN = v; calcSet = true; renderCalc(); } };
    const stop = () => { clearTimeout(wait); clearInterval(rep); wait = rep = 0; };
    b.addEventListener('pointerdown', e => { if (e.button > 0) return; step(); stop(); wait = setTimeout(() => { rep = setInterval(step, 70); }, 380); });
    ['pointerup', 'pointerleave', 'pointercancel'].forEach(n => b.addEventListener(n, stop));
    b.addEventListener('click', e => { if (e.detail === 0) step(); });
    b.addEventListener('contextmenu', e => e.preventDefault());
  });
  $('#inSkip').addEventListener('click', startOb);
  let scrollT;
  slidesEl.addEventListener('scroll', () => {
    clearTimeout(scrollT);
    scrollT = setTimeout(() => {
      const i = Math.round(Math.abs(slidesEl.scrollLeft) / Math.max(1, slidesEl.clientWidth));
      if (i !== slideI && i >= 0 && i <= LAST) { slideI = i; renderIntro(); }
    }, 80);
  }, { passive: true });
  document.addEventListener('keydown', e => {
    if ($('#intro').hidden || document.querySelector('dialog[open]') || (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight')) return;
    const fwd = (e.key === 'ArrowRight') !== (document.documentElement.dir === 'rtl');
    e.preventDefault();
    goSlide(slideI + (fwd ? 1 : -1));
  });
  ['perDay', 'perPack', 'packPrice'].forEach(id => $('#' + id).addEventListener('input', obPreview));
  $('#obNext').addEventListener('click', obNext);
  $('#obBack').addEventListener('click', obBack);
  $('#quitNow').addEventListener('click', () => { ob.mode = 'now'; renderOb(); });
  $('#quitPick').addEventListener('click', () => { ob.mode = 'pick'; if (!$('#quitAt').value) $('#quitAt').value = toLocalInput(Date.now()); renderOb(); $('#quitAt').focus(); });
  $('#obReasons').addEventListener('click', e => chipClick(e, ob.reasons, renderOb));
  $('#ownAdd').addEventListener('click', () => addOwn($('#ownReason'), ob.reasons, renderOb));
  $('#ownReason').addEventListener('keydown', e => { if (e.key === 'Enter') { e.preventDefault(); addOwn($('#ownReason'), ob.reasons, renderOb); } });
});
