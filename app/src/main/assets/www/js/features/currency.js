/* Currency picker: every ISO 4217 currency, searchable. */
/* ---------- currency picker: every ISO 4217 currency, searchable ---------- */
const SUGGEST = ['TND', 'EUR', 'USD', 'DZD', 'MAD', 'LYD', 'EGP', 'SAR', 'AED', 'QAR', 'GBP', 'CAD', 'TRY'];
const fold = v => String(v).toLowerCase().normalize('NFD').replace(/[\u0300-\u036f\u064b-\u0652\u0640]/g, '');
const dn = {};
function curName(c, l) {
  const k = l || loc();
  try { if (!(k in dn)) dn[k] = new Intl.DisplayNames([k], { type: 'currency' }); } catch (e) { dn[k] = null; }
  let n = ''; try { n = dn[k] ? dn[k].of(c) : ''; } catch (e) { n = ''; }
  return n && n !== c ? n : '';
}
const syms = {};
function curSym(c) {
  const k = loc() + c;
  if (k in syms) return syms[k];
  let v = '';
  try {
    const part = new Intl.NumberFormat(loc(), { style: 'currency', currency: c, currencyDisplay: 'narrowSymbol' }).formatToParts(1).find(x => x.type === 'currency');
    v = part && part.value !== c ? part.value : '';
  } catch (e) { v = ''; }
  return (syms[k] = v);
}
function setCur(btn, code) {
  btn.dataset.value = code;
  btn.querySelector('.cc').textContent = code;
  btn.querySelector('.cn').textContent = curName(code);
}
let curTarget = null;
function curRow(c, chosen) {
  const sym = curSym(c);
  return `<button class="cur" type="button" data-cur="${esc(c)}" aria-pressed="${c === chosen}"><b>${esc(c)}</b><span>${esc(curName(c) || c)}</span>${sym ? `<i>${esc(sym)}</i>` : ''}</button>`;
}
function renderCurList() {
  const chosen = curTarget ? curTarget.dataset.value : '';
  const q = fold($('#curQ').value.trim());
  const all = C.CURRENCIES.includes(chosen) || !chosen ? C.CURRENCIES : C.CURRENCIES.concat(chosen);
  let h = '';
  if (!q) {
    const sug = [...new Set([chosen, C.guessCurrency(navLangs)].concat(SUGGEST))].filter(Boolean);
    h = `<h3>${esc(t('cur.suggested'))}</h3>` + sug.map(c => curRow(c, chosen)).join('') + `<h3>${esc(t('cur.all'))}</h3>` + all.map(c => curRow(c, chosen)).join('');
  } else {
    const hit = all.filter(c => fold(c).includes(q) || fold(curName(c)).includes(q) || fold(curName(c, 'en')).includes(q));
    h = hit.length ? hit.map(c => curRow(c, chosen)).join('') : `<p class="curNone">${esc(t('cur.none'))}</p>`;
  }
  $('#curList').innerHTML = h;
}
function openCur(btn) {
  curTarget = btn;
  $('#curQ').value = '';
  renderCurList();
  $('#curDlg').showModal();
  $('#curList').scrollTop = 0;
  const on = $('#curList [aria-pressed=true]');
  if (on) on.focus({ preventScroll: true });
}

onInit(() => {
  ['currency', 'pfCurrency'].forEach(id => $('#' + id).addEventListener('click', e => openCur(e.currentTarget)));
  $('#curQ').addEventListener('input', renderCurList);
  $('#curClose').addEventListener('click', () => $('#curDlg').close());
  $('#curList').addEventListener('click', e => {
    const b = e.target.closest('[data-cur]');
    if (!b || !curTarget) return;
    setCur(curTarget, b.dataset.cur);
    $('#curDlg').close();
    if (curTarget.id === 'currency') obPreview();
    curTarget.focus({ preventScroll: true });
  });
});
