/* Progress, badges, triggers and journal pages. */
page('progress', { tab: 'me', parent: 'me', title: 'prog.title', render: () => renderProgress() });
page('badges', { tab: 'me', parent: 'me', title: 'prog.badges', render: () => renderBadges() });
page('triggers', { tab: 'me', parent: 'me', title: 'prog.triggers', render: () => renderTriggers(state.profile) });
page('journal', { tab: 'me', parent: 'me', title: 'prog.journal', render: () => renderJournal() });

function medal(b) {
  const r = 26, c = 2 * Math.PI * r;
  const label = b.kind === 'days' ? b.n : b.kind === 'cigs' ? (b.n >= 1000 ? b.n / 1000 + 'k' : b.n) : '×' + b.n;
  const fs = String(label).length > 3 ? 13 : 16;
  if (b.earned) {
    return `<svg viewBox="0 0 64 64" aria-hidden="true"><path d="M20 46 16 64l7-3 5 5 4-18Z" fill="var(--coral)"/><path d="M44 46l4 18-7-3-5 5-4-18Z" fill="var(--teal2)"/><circle cx="32" cy="30" r="${r + 2}" fill="url(#gMedal)"/><circle cx="32" cy="30" r="21" fill="none" stroke="rgba(255,255,255,.5)" stroke-width="1.5" stroke-dasharray="2 3"/><text x="32" y="35.5" text-anchor="middle" style="font-family:var(--fd)" font-weight="700" font-size="${fs}" fill="#fff">${label}</text></svg>`;
  }
  const arc = b.progress >= 0.03 ? `<circle cx="32" cy="30" r="${r}" fill="none" stroke="var(--teal2)" stroke-width="4" stroke-linecap="round" stroke-dasharray="${(c * b.progress).toFixed(1)} ${c.toFixed(1)}" transform="rotate(-90 32 30)"/>` : '';
  return `<svg viewBox="0 0 64 64" aria-hidden="true"><circle cx="32" cy="30" r="${r}" fill="var(--bg)" stroke="var(--line)" stroke-width="4"/>${arc}<text x="32" y="35.5" text-anchor="middle" font-weight="600" font-size="${fs}" style="font-family:var(--fd);fill:var(--muted)">${label}</text></svg>`;
}

function renderProgress() {
  const s = stats(), now = Date.now(), p = state.profile;
  $('#pgDays').textContent = fmtInt(s.d);
  $('#pgUnit').textContent = I.dayWord(lang, s.d);
  const weeks = C.calendar(p, state.events, now, 12);
  const wdF = new Intl.DateTimeFormat(loc(), { weekday: 'short' }), moF = new Intl.DateTimeFormat(loc(), { month: 'short' });
  const firstOf = w => w && w.find(d => d.date.getDate() === 1);
  // a month's name over the week it starts in; the first column names its month too, unless the
  // second column already starts one (the two names would run into each other)
  let h = '<span></span>' + weeks.map((w, i) => {
    const day = firstOf(w) || (i === 0 && !firstOf(weeks[1]) ? w[0] : null);
    return `<span class="mo">${day ? esc(moF.format(day.date)) : ''}</span>`;
  }).join('');
  for (let r = 0; r < 7; r++) {
    h += `<span class="wd">${r % 2 === 0 && r < 6 ? esc(wdF.format(weeks[0][r].date)) : ''}</span>`;
    h += weeks.map(w => { const d = w[r]; return `<span class="cell ${d.state}${d.today ? ' today' : ''}" title="${esc(d.date.toLocaleDateString(loc()))}"></span>`; }).join('');
  }
  $('#cal').innerHTML = h;

  const series = C.dailySeries(state.events, now, 14);
  const maxR = Math.max(0, ...series.map(d => d.resisted)), maxS = Math.max(0, ...series.map(d => d.slips));
  const unit = 150 / Math.max(1, maxR + maxS);
  const upH = Math.max(maxR ? 30 : 20, Math.round(maxR * unit)) + 20, dnH = maxS ? Math.round(maxS * unit) + 4 : 4;
  const todayKey = series[series.length - 1].key;
  $('#chart').innerHTML = series.map(d => `<div class="col${d.key === todayKey ? ' today' : ''}" title="${esc(d.date.toLocaleDateString(loc()))}"><div class="up" style="height:${upH}px">${d.resisted ? `<em>${d.resisted}</em><i style="height:${Math.round(d.resisted * unit)}px"></i>` : ''}</div><div class="dn" style="height:${dnH}px">${d.slips ? `<i style="height:${Math.round(d.slips * unit)}px"></i><em>${d.slips}</em>` : ''}</div><span class="dl">${d.date.getDate()}</span></div>`).join('');

}

function renderBadges() {
  const s = stats();
  const bs = C.badges(s);
  $('#earned').textContent = t('prog.earned', { n: bs.filter(b => b.earned).length, total: bs.length });
  $('#badgeGrid').innerHTML = bs.map(b => `<div class="badge${b.earned ? '' : ' off'}">${medal(b)}<span>${esc(t('bd.' + b.id))}</span></div>`).join('');
}

function renderJournal() {
  const evs = state.events.filter(e => e.type !== 'pledge').sort((a, b) => b.at - a.at).slice(0, 80);
  const df = new Intl.DateTimeFormat(loc(), { dateStyle: 'medium', timeStyle: 'short' });
  $('#journalEmpty').hidden = evs.length > 0;
  $('#journalList').innerHTML = evs.map(e => `<li><span class="k ${e.type}"></span><span class="tx"><span>${esc((e.type === 'slip' ? t('ev.slip', { n: e.count || 1 }) : e.type === 'move' ? t('ev.move', { name: t('r.' + e.kind) }) : t('ev.' + e.type)) + (e.trigger ? ' · ' + t('trig.' + e.trigger) : ''))}</span><time>${esc(df.format(e.at))}</time></span><button class="ib" type="button" data-del="${esc(e.id)}" aria-label="${esc(t('prog.delete'))}">${BIN}</button></li>`).join('');
}

function renderTriggers(p) {
  const ts = C.triggerStats(state.events, p.quitAt);
  const max = Math.max(1, ...ts.map(x => x.total));
  $('#trigEmpty').hidden = ts.length > 0;
  $('#tbars').innerHTML = ts.map(x => `<div class="tb"><span class="tbL">${TRIG_IC[x.id]}<span>${esc(t('trig.' + x.id))}</span></span><span class="tbB"><i class="c" style="width:${(x.cravings / max * 100).toFixed(1)}%"></i><i class="s" style="width:${(x.slips / max * 100).toFixed(1)}%"></i></span><b>${x.total}</b></div>`).join('');
  $('#planBox').hidden = !ts.length;
  if (ts.length) { $('#planK').textContent = t('trig.' + ts[0].id); $('#planT').textContent = t('plan.' + ts[0].id); }
  const hs = C.hourStats(state.events, p.quitAt), total = hs.reduce((a, b) => a + b, 0), top = Math.max(...hs);
  $('#hourPanel').hidden = !total;
  if (!total) return;
  const peak = hs.indexOf(top);
  const hf = new Intl.DateTimeFormat(loc(), { hour: '2-digit', minute: '2-digit', hourCycle: 'h23' });
  const at = h => iso(hf.format(new Date(2026, 0, 1, h)));
  $('#hrs').innerHTML = hs.map((n, h) => `<i class="${h === peak && total >= 3 ? 'pk' : ''}" style="height:${(n / top * 100).toFixed(1)}%" title="${esc(at(h))}: ${n}"></i>`).join('');
  $('#hrs').setAttribute('aria-label', t('prog.hours'));
  $('#hrsL').innerHTML = [0, 6, 12, 18].map(h => `<span>${esc(at(h))}</span>`).join('');
  $('#peak').textContent = total >= 3 ? t('prog.peak', { h: at(peak) }) : '';
}

onInit(() => {
  $('#journalList').addEventListener('click', e => {
    const b = e.target.closest('[data-del]');
    if (!b) return;
    const i = state.events.findIndex(x => x.id === b.dataset.del);
    if (i < 0) return;
    const [ev] = state.events.splice(i, 1);
    save(); dropEvent(ev.id); renderAll();
    toast(t('toast.deleted'), () => { state.events.push(ev); state.events.sort((a, c) => a.at - c.at); save(); pushEvent(ev); renderAll(); });
  });
});
