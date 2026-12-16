/* Craving SOS breathing screen, slips and triggers. */
/* ---------- craving SOS ---------- */
const PHASES = [['sos.in', 4], ['sos.hold', 4], ['sos.out', 6]];
const SOS_LEN = 180, CD = 2 * Math.PI * 48;
let sosTimer = null, sosStart = 0;
function openSos() {
  const rs = state.profile.reasons || [];
  $('#sosReasonsBox').hidden = !rs.length;
  $('#sosReasons').innerHTML = rs.map(r => `<span class="chip">${esc(reasonText(r))}</span>`).join('');
  const tips = Array.from({ length: 12 }, (_, i) => i + 1).sort(() => Math.random() - 0.5).slice(0, 3);
  $('#sosTips').innerHTML = tips.map(i => `<li>${esc(t('tip.' + i))}</li>`).join('');
  $('#sos').hidden = false;
  $('#sos').scrollTop = 0;
  document.body.style.overflow = 'hidden';
  const br = $('#breath'); br.classList.remove('go'); void br.offsetWidth; br.classList.add('go');
  sosStart = Date.now();
  sosTick();
  clearInterval(sosTimer);
  sosTimer = setInterval(sosTick, 250);
  $('#sosDone').focus({ preventScroll: true });
}
function sosTick() {
  const sec = (Date.now() - sosStart) / 1000;
  let c = sec % 14, word = PHASES[0][0];
  for (const [k, len] of PHASES) { if (c < len) { word = k; break; } c -= len; }
  $('#breathWord').textContent = t(word);
  const left = Math.max(0, SOS_LEN - Math.floor(sec));
  $('#cdRing').style.strokeDashoffset = String(CD * (1 - left / SOS_LEN));
  $('#sosLeft').textContent = left ? t('sos.left', { time: Math.floor(left / 60) + ':' + pad(left % 60) }) : t('sos.finished');
}
function closeSos() {
  $('#sos').hidden = true; clearInterval(sosTimer); document.body.style.overflow = '';
  $('#breath').classList.remove('go');
  $('#sosBtn').focus({ preventScroll: true });
}

/* ---------- slip ---------- */
const trigChips = sel => C.TRIGGERS.map(id => `<button class="chip" type="button" data-trig="${id}" aria-pressed="${id === sel}">${TRIG_IC[id]}${esc(t('trig.' + id))}</button>`).join('');
let slipN = 1, slipTrig = null;
function openSlip() { slipN = 1; slipTrig = null; $('#slipCount').textContent = '1'; $('#slipTrig').innerHTML = trigChips(null); $('#slipDlg').showModal(); }
const slipExtra = () => slipTrig ? { count: slipN, trigger: slipTrig } : { count: slipN };
let trigFor = null;
function askTrigger(ev) { trigFor = ev; $('#trigList').innerHTML = trigChips(null); $('#trigDlg').showModal(); }
function closeTrig() { $('#trigDlg').close(); }
function closeSlip() { $('#slipDlg').close(); }

onInit(() => {
  $('#sosBtn').addEventListener('click', openSos);
  $('#sosClose').addEventListener('click', closeSos);
  $('#sosDone').addEventListener('click', () => { const ev = addEvent('craving'); closeSos(); askTrigger(ev); });
  $('#trigList').addEventListener('click', e => {
    const b = e.target.closest('[data-trig]');
    if (!b || !trigFor) return;
    const ev = state.events.find(x => x.id === trigFor.id);
    if (ev) { ev.trigger = b.dataset.trig; save(); pushEvent(ev); renderAll(); }
    closeTrig();
    toast(t('trig.saved'));
  });
  $('#trigSkip').addEventListener('click', closeTrig);
  $('#trigDlg').addEventListener('close', () => { trigFor = null; setTimeout(checkUnlocks, 400); });
  $('#sosSmoked').addEventListener('click', () => { closeSos(); openSlip(); });
  $('#slipBtn').addEventListener('click', openSlip);
  $('#slipMinus').addEventListener('click', () => { slipN = Math.max(1, slipN - 1); $('#slipCount').textContent = slipN; });
  $('#slipPlus').addEventListener('click', () => { slipN = Math.min(200, slipN + 1); $('#slipCount').textContent = slipN; });
  $('#slipTrig').addEventListener('click', e => {
    const b = e.target.closest('[data-trig]');
    if (!b) return;
    slipTrig = slipTrig === b.dataset.trig ? null : b.dataset.trig;
    $$('#slipTrig [data-trig]').forEach(x => x.setAttribute('aria-pressed', x.dataset.trig === slipTrig));
  });
  $('#slipSave').addEventListener('click', () => { addEvent('slip', slipExtra()); closeSlip(); toast(t('toast.slip')); });
  $('#slipRestart').addEventListener('click', () => { addEvent('slip', slipExtra()); closeSlip(); restart(); });
  $('#slipCancel').addEventListener('click', closeSlip);
});
