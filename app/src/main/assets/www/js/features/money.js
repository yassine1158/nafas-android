/* Money page: savings, growth chart, goal, packs not bought, life won back. */
function renderMoney() {
  const p = state.profile, s = stats();
  $('#saved').textContent = money(s.money);
  $('#year').textContent = t('home.year', { money: money(yearMoney(s)) });
  renderPacks(s.cigsAvoided / p.perPack, p.perPack);
  const life = C.lifeMin(s);
  $('#lifeV').textContent = life < 1 ? t('dur.m', { n: 0 }) : fmtDur(life * C.MIN);
  renderGoal(s);
  drawMoney();
}
page('money', { tab: 'home', parent: 'home', title: 'pg.money', render: renderMoney, tick: n => { if (n % 5 === 0) renderMoney(); } });

function renderGoal(s) {
  const g = state.profile.goal;
  $('#goalEmpty').hidden = !!g;
  $('#goalOn').hidden = !g;
  if (!g) return;
  const st = C.goalStatus(g, s, state.profile, Date.now());
  $('#gName').textContent = g.name;
  $('#gPct').textContent = pct(st.fraction);
  $('#gAmt').textContent = money(Math.min(s.money, g.price)) + ' / ' + money(g.price);
  $('#gBar').style.width = (st.fraction * 100).toFixed(1) + '%';
  const eta = $('#gEta');
  eta.className = st.reached ? 'gDone' : 'muted';
  eta.textContent = st.reached ? t('goal.done') : st.etaAt ? t('goal.eta', { date: new Intl.DateTimeFormat(loc(), { dateStyle: 'medium' }).format(st.etaAt) }) : '';
}

function yearMoney(s) {
  const p = state.profile, rate = p.perDay * p.packPrice / p.perPack, el = s.elapsedMs / C.DAY;
  return el < 365 ? s.money + rate * (365 - el) : rate * 365;
}

let lastPacks = -1;
function renderPacks(packs, perPack) {
  $('#packN').textContent = fmt1(packs);
  $('#packHint').textContent = t('home.packHint', { n: perPack });
  const key = Math.floor(packs * 50);
  if (key === lastPacks && $('#packs').children.length) return;
  lastPacks = key;
  const CAP = 48, full = Math.floor(packs), part = packs - full;
  const block = f => `<i class="pk"><b style="height:${(f * 100).toFixed(0)}%"></b></i>`;
  let h = '';
  if (full + 1 <= CAP) { h = block(1).repeat(full) + block(part); }
  else { h = block(1).repeat(CAP - 1) + `<span class="more">${esc(t('home.more', { n: fmtInt(full - CAP + 1) }))}</span>`; }
  $('#packs').innerHTML = h;
}

/* money growth chart: solid where it happened, dashed where it is heading */
function drawMoney() {
  const svg = $('#moneyFig svg');
  if (!svg || !state.profile || $('#moneyFig').offsetParent === null) return;
  const W = svg.clientWidth, H = svg.clientHeight;
  if (!W || !H) return;
  const p = state.profile, s = stats();
  const per = p.packPrice / p.perPack, rate = p.perDay * per;
  const el = s.elapsedMs / C.DAY, hz = Math.max(365, Math.ceil(el * 1.15));
  const slips = state.events.filter(e => e.type === 'slip' && e.at >= p.quitAt).map(e => [(e.at - p.quitAt) / C.DAY, e.count || 1]);
  const val = d => { let c = 0; for (const [sd, n] of slips) if (sd <= d) c += n; return Math.max(0, (d * p.perDay - c) * per); };
  const nowV = s.money, endV = nowV + rate * Math.max(0, hz - el);
  const yMax = Math.max(endV, nowV) * 1.08 || 1;
  const L = 4, R = 6, T = 30, B = 30, iw = W - L - R, ih = H - T - B, base = T + ih;
  const X = d => L + d / hz * iw, Y = v => T + (1 - v / yMax) * ih;
  const f = n => n.toFixed(1);
  let past = '';
  const N = Math.max(2, Math.min(80, Math.ceil(el * 2)));
  for (let i = 0; i <= N; i++) { const d = el * i / N; past += (i ? 'L' : 'M') + f(X(d)) + ' ' + f(Y(val(d))); }
  const area = past + `L${f(X(el))} ${f(base)}L${f(X(0))} ${f(base)}Z`;
  const fut = `M${f(X(el))} ${f(Y(nowV))}L${f(X(hz))} ${f(Y(endV))}`;
  const marks = [[30, 'bd.d30'], [182, 'bd.d180'], [365, 'bd.d365']].filter(m => m[0] <= hz);
  const grid = marks.map(([d, k]) => {
    const x = X(d), anchor = x < 40 ? 'start' : x > W - 40 ? 'end' : 'middle';
    return `<line x1="${f(x)}" y1="${T - 6}" x2="${f(x)}" y2="${f(base)}" stroke="var(--line)" stroke-dasharray="3 4"/><text x="${f(x)}" y="${f(base + 21)}" text-anchor="${anchor}">${esc(t(k))}</text>`;
  }).join('');
  const tx = X(el), ty = Y(nowV), left = tx < W / 2;
  const summit = tx < W - 170 ? `<text class="hl" x="${f(X(hz))}" y="${f(Y(endV) - 12)}" text-anchor="end">${esc(money(endV))}</text>` : '';
  svg.innerHTML = `<defs><linearGradient id="gMoney" x1="0" y1="0" x2="0" y2="1"><stop offset="0" style="stop-color:var(--teal);stop-opacity:.38"/><stop offset="1" style="stop-color:var(--teal);stop-opacity:0"/></linearGradient></defs>`
    + `<line x1="${L}" y1="${f(base)}" x2="${f(W - R)}" y2="${f(base)}" stroke="var(--line)" stroke-width="1.5"/>` + grid
    + `<path d="${fut}L${f(X(hz))} ${f(base)}L${f(X(el))} ${f(base)}Z" fill="var(--teal)" opacity=".07"/>`
    + `<path d="${fut}" fill="none" stroke="var(--teal2)" stroke-width="2.5" stroke-dasharray="7 7" stroke-linecap="round"/>`
    + `<path class="area" d="${area}" fill="url(#gMoney)"/>`
    + `<path d="${past}" fill="none" stroke="var(--teal)" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round"/>`
    + summit
    + `<circle cx="${f(tx)}" cy="${f(ty)}" r="7" fill="var(--teal)" stroke="var(--card)" stroke-width="3"/>`
    + `<text class="hl" x="${f(left ? tx + 12 : tx - 12)}" y="${f(ty - 18)}" text-anchor="${left ? 'start' : 'end'}">${esc(t('home.today'))}</text>`;
  $('#moneyCap').textContent = t('home.year', { money: money(yearMoney(s)) });
}
const moneyRO = new ResizeObserver(() => drawMoney());
moneyRO.observe($('#moneyFig'));

function openGoal() {
  const g = state.profile.goal;
  $('#goalNameIn').value = g ? g.name : '';
  $('#goalPriceIn').value = g ? g.price : '';
  $('#goalCur').textContent = '(' + state.profile.currency + ')';
  $('#goalErr').textContent = '';
  $('#goalRemove').hidden = !g;
  $('#goalDlg').showModal();
}

onInit(() => {
  $('#goalSet').addEventListener('click', openGoal);
  $('#goalEdit').addEventListener('click', openGoal);
  $('#goalCancel').addEventListener('click', () => $('#goalDlg').close());
  $('#goalRemove').addEventListener('click', () => { $('#goalDlg').close(); touchProfile({ goal: null }); });
  $('#goalForm').addEventListener('submit', e => {
    e.preventDefault();
    const name = $('#goalNameIn').value.trim().slice(0, 60), price = C.parseNum($('#goalPriceIn').value);
    if (!name || !(price > 0 && price <= 1e9)) { $('#goalErr').textContent = t('err.goal'); (name ? $('#goalPriceIn') : $('#goalNameIn')).focus(); return; }
    $('#goalDlg').close();
    touchProfile({ goal: { name, price } });
    toast(t('toast.saved'));
  });
});
